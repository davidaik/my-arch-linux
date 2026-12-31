pragma Singleton
pragma ComponentBehavior: Bound

// Ai — LLM chat service (dots-hyprland services/Ai.qml, D-215).
//
// Supports the Gemini, OpenAI-compatible and Mistral API formats by writing a
// small bash script per request (curl streaming) and parsing the response lines
// with an ApiStrategy. Models: Gemini Helium, GPT-6.2 Sol, DeepSeek Flash and
// DeepSeek V4 Pro (D-217), custom OpenAI-compatible models from
// ShellSettings.aiExtraModels and local Ollama models discovered from
// `ollama list`. API keys live in the login keyring
// (KeyringStorage), system prompt / tool / temperature / model in
// ShellSettings (settings.json). Hats off to dots-hyprland's Ai service.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "ai"

Singleton {
    id: root

    property Component aiMessageComponent: AiMessageData {}
    property Component aiModelComponent: AiModel {}
    property Component geminiApiStrategy: GeminiApiStrategy {}
    property Component openaiApiStrategy: OpenAiApiStrategy {}
    property Component mistralApiStrategy: MistralApiStrategy {}
    readonly property string interfaceRole: "interface"
    readonly property string apiKeyEnvVarName: "API_KEY"

    signal responseFinished()

    // --- Local paths (D-112: runtime state stays in ~/.config/quickshell-state)
    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property string stateDir: home + "/.config/quickshell-state/ai"
    readonly property string promptsDir: stateDir + "/prompts"
    readonly property string chatsDir: stateDir + "/chats"
    readonly property string defaultPromptsDir: Quickshell.shellPath("defaults/ai/prompts")
    readonly property string cacheDir: home + "/.cache/quickshell/ai"
    readonly property string requestScriptFilePath: cacheDir + "/request.sh"
    property string pendingFilePath: ""

    // --- Prompt substitutions (dots SystemInfo/DateTime/ToplevelManager) -----
    property string distroName: "Linux"

    function nowString() {
        var d = new Date()
        try {
            return d.toLocaleDateString(Qt.locale(), "dddd, d MMMM yyyy")
                + ", " + d.toLocaleTimeString(Qt.locale(), "HH:mm")
        } catch (e) {
            return d.toString()
        }
    }

    function activeWindowClass() {
        var w = Hyprland.activeToplevel
        if (!w)
            return "Unknown"
        var id = w.appId !== undefined ? String(w.appId) : ""
        if (id === "" && w.wayland)
            id = String(w.wayland.appId || "")
        return id !== "" ? id : "Unknown"
    }

    property string systemPrompt: {
        var prompt = String(ShellSettings.aiSystemPrompt || "")
        var subs = root.promptSubstitutions
        for (var key in subs)
            prompt = prompt.split(key).join(subs[key])
        return prompt
    }

    property var promptSubstitutions: ({
        "{DISTRO}": root.distroName,
        "{DATETIME}": root.nowString(),
        "{WINDOWCLASS}": root.activeWindowClass(),
        "{DE}": "Hyprland (Wayland)"
    })

    // --- Conversation state --------------------------------------------------
    property var messageIDs: []
    property var messageByID: ({})
    readonly property var apiKeys: KeyringStorage.keyringData?.apiKeys ?? {}
    readonly property var apiKeysLoaded: KeyringStorage.loaded
    readonly property bool currentModelHasApiKey: {
        const model = models[currentModelId]
        if (!model || !model.requires_key) return true
        if (!apiKeysLoaded) return false
        const key = apiKeys[model.key_id]
        return (key?.length > 0)
    }
    property var postResponseHook
    property real temperature: ShellSettings.aiTemperature
    property QtObject tokenCount: QtObject {
        property int input: -1
        property int output: -1
        property int total: -1
    }

    function idForMessage(message) {
        return Date.now().toString(36) + Math.random().toString(36).substr(2, 8)
    }

    function safeModelName(modelName) {
        return String(modelName).replace(/:/g, "_").replace(/ /g, "-").replace(/\//g, "-")
    }

    property list<var> defaultPrompts: []
    property list<var> userPrompts: []
    property list<var> promptFiles: [...defaultPrompts, ...userPrompts]
    property list<var> savedChats: []

    // --- Tools / functions (dots ai.tools; functions only work with Gemini and
    // the OpenAI/Custom formats) ----------------------------------------------
    property string currentTool: ShellSettings.aiTool || "functions"
    property var tools: {
        "gemini": {
            "functions": [{ "functionDeclarations": [
                {
                    "name": "switch_to_search_mode",
                    "description": "Search the web",
                },
                {
                    "name": "get_shell_config",
                    "description": "Get the desktop shell config file contents",
                },
                {
                    "name": "set_shell_config",
                    "description": "Set a field in the desktop graphical shell config file. Must only be used after `get_shell_config`.",
                    "parameters": {
                        "type": "object",
                        "properties": {
                            "key": {
                                "type": "string",
                                "description": "The key to set, e.g. `barBorderless`. MUST NOT BE GUESSED, use `get_shell_config` to see what keys are available before setting.",
                            },
                            "value": {
                                "type": "string",
                                "description": "The value to set, e.g. `true`"
                            }
                        },
                        "required": ["key", "value"]
                    }
                },
                {
                    "name": "run_shell_command",
                    "description": "Run a shell command in bash and get its output. Use this only for quick commands that don't require user interaction. For commands that require interaction, ask the user to run manually instead.",
                    "parameters": {
                        "type": "object",
                        "properties": {
                            "command": {
                                "type": "string",
                                "description": "The bash command to run",
                            },
                        },
                        "required": ["command"]
                    }
                },
            ] }],
            "search": [{ "google_search": {} }],
            "none": []
        },
        "openai": {
            "functions": [
                {
                    "type": "function",
                    "function": {
                        "name": "get_shell_config",
                        "description": "Get the desktop shell config file contents",
                        "parameters": {}
                    },
                },
                {
                    "type": "function",
                    "function": {
                        "name": "set_shell_config",
                        "description": "Set a field in the desktop graphical shell config file. Must only be used after `get_shell_config`.",
                        "parameters": {
                            "type": "object",
                            "properties": {
                                "key": {
                                    "type": "string",
                                    "description": "The key to set, e.g. `barBorderless`. MUST NOT BE GUESSED, use `get_shell_config` to see what keys are available before setting.",
                                },
                                "value": {
                                    "type": "string",
                                    "description": "The value to set, e.g. `true`"
                                }
                            },
                            "required": ["key", "value"]
                        }
                    }
                },
                {
                    "type": "function",
                    "function": {
                        "name": "run_shell_command",
                        "description": "Run a shell command in bash and get its output. Use this only for quick commands that don't require user interaction. For commands that require interaction, ask the user to run manually instead.",
                        "parameters": {
                            "type": "object",
                            "properties": {
                                "command": {
                                    "type": "string",
                                    "description": "The bash command to run",
                                },
                            },
                            "required": ["command"]
                        }
                    },
                },
            ],
            "search": [],
            "none": [],
        },
        "mistral": {
            "functions": [
                {
                    "type": "function",
                    "function": {
                        "name": "get_shell_config",
                        "description": "Get the desktop shell config file contents",
                        "parameters": {}
                    },
                },
                {
                    "type": "function",
                    "function": {
                        "name": "set_shell_config",
                        "description": "Set a field in the desktop graphical shell config file. Must only be used after `get_shell_config`.",
                        "parameters": {
                            "type": "object",
                            "properties": {
                                "key": {
                                    "type": "string",
                                    "description": "The key to set, e.g. `barBorderless`. MUST NOT BE GUESSED, use `get_shell_config` to see what keys are available before setting.",
                                },
                                "value": {
                                    "type": "string",
                                    "description": "The value to set, e.g. `true`"
                                }
                            },
                            "required": ["key", "value"]
                        }
                    }
                },
                {
                    "type": "function",
                    "function": {
                        "name": "run_shell_command",
                        "description": "Run a shell command in bash and get its output. Use this only for quick commands that don't require user interaction. For commands that require interaction, ask the user to run manually instead.",
                        "parameters": {
                            "type": "object",
                            "properties": {
                                "command": {
                                    "type": "string",
                                    "description": "The bash command to run",
                                },
                            },
                            "required": ["command"]
                        }
                    },
                },
            ],
            "search": [],
            "none": [],
        }
    }
    property list<var> availableTools: {
        const fmt = root.models[root.currentModelId]?.api_format || "openai"
        return Object.keys(root.tools[fmt] || {})
    }
    property var toolDescriptions: {
        "functions": Translation.tr("Commands, edit configs, search.\nTakes an extra turn to switch to search mode if that's needed"),
        "search": Translation.tr("Gives the model search capabilities (immediately)"),
        "none": Translation.tr("Disable tools")
    }

    // --- Models (dots ai.models; policy 2 = Local only hides online models) ---
    // The built-in online models live here; `models` is rebuilt by
    // rebuildModels() to combine them with aiExtraModels and local Ollama
    // models, and to drop online models under the Local only policy.
    property var builtinModels: {
        "gemini-helium": aiModelComponent.createObject(root, {
            "name": "Gemini Helium",
            "icon": "google-gemini-symbolic",
            "description": Translation.tr("Online | Google's model\nBest-in-class intelligence with speed and efficiency for high-volume workloads, parallel subagents, and complex everyday tasks."),
            "homepage": "https://aistudio.google.com",
            "endpoint": "https://generativelanguage.googleapis.com/v1beta/models/gemini-helium:streamGenerateContent",
            "model": "gemini-helium",
            "requires_key": true,
            "key_id": "gemini",
            "key_get_link": "https://aistudio.google.com/app/apikey",
            "key_get_description": Translation.tr("**Pricing**: free tier available. Data on the free tier is used for training.\n\n**Instructions**: Log into Google account, allow AI Studio to create Google Cloud project or whatever it asks, go back and click Get API key"),
            "api_format": "gemini",
            "supports_temperature": false,
        }),
        "gpt-6.2-sol": aiModelComponent.createObject(root, {
            "name": "GPT-6.2 Sol",
            "icon": "openai-symbolic",
            "description": Translation.tr("Online | OpenAI's model\nOur go-to model for everyday work, from coding to powering agents at scale."),
            "homepage": "https://platform.openai.com",
            "endpoint": "https://api.openai.com/v1/chat/completions",
            "model": "gpt-6.2-sol",
            "requires_key": true,
            "key_id": "openai",
            "key_get_link": "https://platform.openai.com/api-keys",
            "key_get_description": Translation.tr("**Pricing**: pay per token ($2 / $10 per 1M input / output).\n\n**Instructions**: Log into the OpenAI platform, go to API keys, click Create new secret key and copy it"),
            "api_format": "openai",
            "supports_temperature": false,
        }),
        "deepseek-flash": aiModelComponent.createObject(root, {
            "name": "DeepSeek Flash",
            "icon": "deepseek-symbolic",
            "description": Translation.tr("Online | DeepSeek's model\nDeepSeek-V4.1-Flash: fast, low-cost reasoning with thinking mode and vision support."),
            "homepage": "https://platform.deepseek.com",
            "endpoint": "https://api.deepseek.com/chat/completions",
            "model": "deepseek-flash",
            "requires_key": true,
            "key_id": "deepseek",
            "key_get_link": "https://platform.deepseek.com/api_keys",
            "key_get_description": Translation.tr("**Pricing**: pay per token ($0.15 / $0.60 per 1M input / output off-peak).\n\n**Instructions**: Log into the DeepSeek platform, go to API keys, click Create new API key and copy it"),
            "api_format": "openai",
            "supports_temperature": false,
        }),
        "deepseek-v4-pro": aiModelComponent.createObject(root, {
            "name": "DeepSeek V4 Pro",
            "icon": "deepseek-symbolic",
            "description": Translation.tr("Online | DeepSeek's model\nDeepSeek-V4-Pro: stronger reasoning with thinking mode; no vision support."),
            "homepage": "https://platform.deepseek.com",
            "endpoint": "https://api.deepseek.com/chat/completions",
            "model": "deepseek-v4-pro",
            "requires_key": true,
            "key_id": "deepseek",
            "key_get_link": "https://platform.deepseek.com/api_keys",
            "key_get_description": Translation.tr("**Pricing**: pay per token ($0.66 / $1.98 per 1M input / output off-peak).\n\n**Instructions**: Log into the DeepSeek platform, go to API keys, click Create new API key and copy it"),
            "api_format": "openai",
            "supports_temperature": false,
        }),
    }
    property var models: ({})
    property var modelList: []
    property var ollamaModelNames: []
    property var currentModelId: ShellSettings.aiModel || "gemini-helium"

    property var apiStrategies: {
        "openai": openaiApiStrategy.createObject(root),
        "gemini": geminiApiStrategy.createObject(root),
        "mistral": mistralApiStrategy.createObject(root),
    }
    property ApiStrategy currentApiStrategy: apiStrategies[models[currentModelId]?.api_format || "openai"]
    // True when the current model accepts our temperature setting; built-in
    // reasoning models manage their own sampling (D-218).
    readonly property bool currentModelSupportsTemperature: models[currentModelId]?.supports_temperature !== false

    function guessModelLogo(model) {
        if (model.includes("llama")) return "ollama-symbolic"
        if (model.includes("gemma")) return "google-gemini-symbolic"
        if (model.includes("deepseek")) return "deepseek-symbolic"
        if (/^phi\d*:/i.test(model)) return "microsoft-symbolic"
        if (model.includes("mistral")) return "mistral-symbolic"
        return "ollama-symbolic"
    }

    function guessModelName(model) {
        const replaced = String(model).replace(/-/g, " ").replace(/:/g, " ")
        let words = replaced.split(" ")
        words[words.length - 1] = words[words.length - 1].replace(/(\d+)b$/, (_, num) => `${num}B`)
        words = words.map(word => word.charAt(0).toUpperCase() + word.slice(1))
        if (words[words.length - 1] === "Latest") words.pop()
        else words[words.length - 1] = `(${words[words.length - 1]})`
        return words.join(" ")
    }

    function rebuildModels() {
        const next = {}
        const localOnly = ShellSettings.aiChatPolicy === 2
        if (!localOnly && root.builtinModels)
            Object.assign(next, root.builtinModels)
        const extras = ShellSettings.aiExtraModels || []
        for (let i = 0; i < extras.length; i++) {
            const model = extras[i]
            if (!model || !model.model)
                continue
            if (localOnly && !String(model.endpoint || "").includes("localhost"))
                continue
            next[root.safeModelName(model.model)] = root.aiModelComponent.createObject(root, model)
        }
        for (let j = 0; j < root.ollamaModelNames.length; j++) {
            const model = root.ollamaModelNames[j]
            next[root.safeModelName(model)] = root.aiModelComponent.createObject(root, {
                "name": root.guessModelName(model),
                "icon": root.guessModelLogo(model),
                "description": Translation.tr("Local Ollama model | %1").arg(model),
                "homepage": `https://ollama.com/library/${model}`,
                "endpoint": "http://localhost:11434/v1/chat/completions",
                "model": model,
                "requires_key": false,
            })
        }
        root.models = next
        root.modelList = Object.keys(next)
    }

    Connections {
        target: ShellSettings
        function onAiExtraModelsChanged() {
            root.rebuildModels()
        }
        function onAiChatPolicyChanged() {
            root.rebuildModels()
        }
    }

    // --- Disk-backed lists and local Ollama discovery ------------------------
    Process {
        id: setupDirs
        running: true
        command: ["mkdir", "-p", root.defaultPromptsDir, root.promptsDir, root.chatsDir, root.cacheDir]
        onExited: (exitCode, exitStatus) => {
            getDefaultPrompts.running = true
            getUserPrompts.running = true
            getSavedChats.running = true
            getOllamaModels.running = true
        }
    }

    Process {
        id: getOllamaModels
        command: ["bash", Quickshell.shellPath("scripts/ai/show-installed-ollama-models.sh")]
        stdout: SplitParser {
            onRead: data => {
                try {
                    if (data.length === 0) return
                    const dataJson = JSON.parse(data)
                    if (!Array.isArray(dataJson)) return
                    root.ollamaModelNames = dataJson
                    root.rebuildModels()
                } catch (e) {
                    console.log("Could not fetch Ollama models:", e)
                }
            }
        }
    }

    Process {
        id: getDefaultPrompts
        command: ["ls", "-1", root.defaultPromptsDir]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                if (String(this.text || "").length === 0) return
                root.defaultPrompts = String(this.text).split("\n")
                    .filter(fileName => fileName.endsWith(".md") || fileName.endsWith(".txt"))
                    .map(fileName => `${root.defaultPromptsDir}/${fileName}`)
            }
        }
    }

    Process {
        id: getUserPrompts
        command: ["ls", "-1", root.promptsDir]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                if (String(this.text || "").length === 0) return
                root.userPrompts = String(this.text).split("\n")
                    .filter(fileName => fileName.endsWith(".md") || fileName.endsWith(".txt"))
                    .map(fileName => `${root.promptsDir}/${fileName}`)
            }
        }
    }

    Process {
        id: getSavedChats
        command: ["ls", "-1", root.chatsDir]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                if (String(this.text || "").length === 0) return
                root.savedChats = String(this.text).split("\n")
                    .filter(fileName => fileName.endsWith(".json"))
                    .map(fileName => `${root.chatsDir}/${fileName}`)
            }
        }
    }

    Process {
        id: osReleaseProc
        running: true
        command: ["bash", "-c", ". /etc/os-release 2>/dev/null; printf '%s' \"${PRETTY_NAME:-Linux}\""]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var t = String(this.text || "").trim()
                if (t.length > 0)
                    root.distroName = t
            }
        }
    }

    Component.onCompleted: {
        root.rebuildModels()
        setModel(currentModelId, false, false)
    }

    // --- Messages ------------------------------------------------------------
    function addMessage(message, role) {
        if (!message || message.length === 0) return
        const aiMessage = aiMessageComponent.createObject(root, {
            "role": role,
            "content": message,
            "rawContent": message,
            "thinking": false,
            "done": true,
        })
        const id = idForMessage(aiMessage)
        root.messageByID[id] = aiMessage
        root.messageIDs = [...root.messageIDs, id]
    }

    function removeMessage(index) {
        if (index < 0 || index >= messageIDs.length) return
        const id = root.messageIDs[index]
        root.messageIDs.splice(index, 1)
        root.messageIDs = [...root.messageIDs]
        delete root.messageByID[id]
    }

    function addApiKeyAdvice(model) {
        if (!model) return
        root.addMessage(
            Translation.tr('To set an API key, pass it with the %4 command\n\nTo view the key, pass "get" with the command<br/>\n\n### For %1:\n\n**Link**: %2\n\n%3')
                .arg(model.name).arg(model.key_get_link).arg(model.key_get_description ?? Translation.tr("<i>No further instruction provided</i>")).arg("/key"),
            Ai.interfaceRole
        )
    }

    function getModel() {
        const model = models[currentModelId]
        if (model) return model
        return aiModelComponent.createObject(root, {
            "name": currentModelId || "(no model)",
            "icon": "spark-symbolic",
            "description": "",
            "endpoint": "",
            "model": currentModelId || "",
            "requires_key": false,
        })
    }

    function setModel(modelId, feedback = true, setPersistentState = true) {
        if (!modelId) modelId = ""
        modelId = String(modelId).toLowerCase()
        if (modelList.indexOf(modelId) !== -1) {
            const model = models[modelId]
            // Policy "Local only" blocks online models.
            if (ShellSettings.aiChatPolicy === 2 && !String(model.endpoint).includes("localhost")) {
                root.addMessage(
                    Translation.tr("Online models disallowed\n\nControlled by the AI policy (Local only)"),
                    root.interfaceRole
                )
                return
            }
            if (setPersistentState) {
                ShellSettings.setAiModel(modelId)
                root.currentModelId = modelId
            }
            if (feedback) root.addMessage(Translation.tr("Model set to %1").arg(model.name), root.interfaceRole)
            if (model.requires_key) {
                if (root.apiKeysLoaded && (!root.apiKeys[model.key_id] || root.apiKeys[model.key_id].length === 0))
                    root.addApiKeyAdvice(model)
            }
        } else {
            if (feedback)
                root.addMessage(Translation.tr("Invalid model. Supported: \n```\n") + modelList.join("\n```\n```\n") + "\n```", Ai.interfaceRole)
        }
    }

    function setTool(tool) {
        const fmt = models[currentModelId]?.api_format || "openai"
        if (!root.tools[fmt] || !(tool in root.tools[fmt])) {
            root.addMessage(Translation.tr("Invalid tool. Supported tools:\n- %1").arg(root.availableTools.join("\n- ")), root.interfaceRole)
            return false
        }
        root.currentTool = tool
        ShellSettings.setAiTool(tool)
        return true
    }

    function getTemperature() {
        return root.temperature
    }

    function setTemperature(value) {
        if (value == NaN || value < 0 || value > 2) {
            root.addMessage(Translation.tr("Temperature must be between 0 and 2"), Ai.interfaceRole)
            return
        }
        ShellSettings.setAiTemperature(value)
        root.temperature = value
        root.addMessage(Translation.tr("Temperature set to %1").arg(value), Ai.interfaceRole)
    }

    function setApiKey(key) {
        const model = models[currentModelId]
        if (!model) return
        if (!model.requires_key) {
            root.addMessage(Translation.tr("%1 does not require an API key").arg(model.name), Ai.interfaceRole)
            return
        }
        if (!key || key.length === 0) {
            root.addApiKeyAdvice(model)
            return
        }
        KeyringStorage.setNestedField(["apiKeys", model.key_id], key.trim())
        root.addMessage(Translation.tr("API key set for %1").arg(model.name), Ai.interfaceRole)
    }

    function printApiKey() {
        const model = models[currentModelId]
        if (!model) return
        if (model.requires_key) {
            const key = root.apiKeys[model.key_id]
            if (key) {
                root.addMessage(Translation.tr("API key:\n\n```txt\n%1\n```").arg(key), Ai.interfaceRole)
            } else {
                root.addMessage(Translation.tr("No API key set for %1").arg(model.name), Ai.interfaceRole)
            }
        } else {
            root.addMessage(Translation.tr("%1 does not require an API key").arg(model.name), Ai.interfaceRole)
        }
    }

    function printTemperature() {
        if (!root.currentModelSupportsTemperature) {
            root.addMessage(Translation.tr("Temperature: provider default (this model manages its own sampling)"), Ai.interfaceRole)
            return
        }
        root.addMessage(Translation.tr("Temperature: %1").arg(root.temperature), Ai.interfaceRole)
    }

    function printPrompt() {
        root.addMessage(Translation.tr("The current system prompt is\n\n---\n\n%1").arg(ShellSettings.aiSystemPrompt), root.interfaceRole)
    }

    function clearMessages() {
        root.messageIDs = []
        root.messageByID = ({})
        root.tokenCount.input = -1
        root.tokenCount.output = -1
        root.tokenCount.total = -1
    }

    // --- System prompt loading -----------------------------------------------
    FileView {
        id: promptLoader
        watchChanges: false
        path: ""
        printErrors: false
        onLoaded: {
            ShellSettings.setAiSystemPrompt(String(promptLoader.text() || ""))
            root.addMessage(Translation.tr("Loaded the following system prompt\n\n---\n\n%1").arg(ShellSettings.aiSystemPrompt), root.interfaceRole)
        }
    }

    function loadPrompt(filePath) {
        promptLoader.path = ""
        promptLoader.path = String(filePath || "")
        promptLoader.reload()
    }

    // --- Request pipeline -----------------------------------------------------
    FileView {
        id: requesterScriptFile
    }

    Process {
        id: requester
        property var baseCommand: ["bash"]
        property AiMessageData message
        property ApiStrategy currentStrategy
        property var extraEnvironment: ({})

        function markDone() {
            requester.message.done = true
            if (root.postResponseHook) {
                root.postResponseHook()
                root.postResponseHook = null
            }
            root.saveChat("lastSession")
            root.responseFinished()
        }

        function makeRequest() {
            const model = models[currentModelId]
            if (!model) {
                root.addMessage(Translation.tr("No model is available. Pick one with /model."), Ai.interfaceRole)
                return
            }

            // Fetch API keys if needed
            if (model.requires_key && !KeyringStorage.loaded)
                KeyringStorage.fetchKeyringData()

            requester.currentStrategy = root.currentApiStrategy
            requester.currentStrategy.reset()

            /* Put API key in environment variable */
            var env = {}
            if (model.requires_key)
                env[root.apiKeyEnvVarName] = root.apiKeys ? (root.apiKeys[model.key_id] ?? "") : ""
            requester.extraEnvironment = env

            /* Build endpoint, request data */
            const endpoint = root.currentApiStrategy.buildEndpoint(model)
            const messageArray = root.messageIDs.map(id => root.messageByID[id])
            const filteredMessageArray = messageArray.filter(message => message.role !== Ai.interfaceRole)
            const tools = (root.tools[model.api_format] || {})[root.currentTool]
            const data = root.currentApiStrategy.buildRequestData(model, filteredMessageArray, root.systemPrompt, root.temperature, tools, root.pendingFilePath)

            let requestHeaders = {
                "Content-Type": "application/json",
            }

            /* Create local message object */
            requester.message = root.aiMessageComponent.createObject(root, {
                "role": "assistant",
                "model": currentModelId,
                "content": "",
                "rawContent": "",
                "thinking": true,
                "done": false,
            })
            const id = idForMessage(requester.message)
            root.messageByID[id] = requester.message
            root.messageIDs = [...root.messageIDs, id]

            /* Build header string for curl */
            let headerString = Object.entries(requestHeaders)
                .filter(([k, v]) => v && v.length > 0)
                .map(([k, v]) => `-H '${k}: ${v}'`)
                .join(' ')

            const authHeader = requester.currentStrategy.buildAuthorizationHeader(root.apiKeyEnvVarName)
            const scriptShebang = "#!/usr/bin/env bash\n"

            let scriptFileSetupContent = ""
            if (root.pendingFilePath && root.pendingFilePath.length > 0) {
                requester.message.localFilePath = root.pendingFilePath
                scriptFileSetupContent = requester.currentStrategy.buildScriptFileSetup(root.pendingFilePath)
                root.pendingFilePath = ""
            }

            let scriptRequestContent = ""
            scriptRequestContent += `curl --no-buffer "${endpoint}"`
                + ` ${headerString}`
                + (authHeader ? ` ${authHeader}` : "")
                + ` --data '${root.shellSingleQuoteEscape(JSON.stringify(data))}'`
                + "\n"

            const scriptContent = requester.currentStrategy.finalizeScriptContent(scriptShebang + scriptFileSetupContent + scriptRequestContent)
            const shellScriptPath = root.trimFileProtocol(root.requestScriptFilePath)
            requesterScriptFile.path = Qt.resolvedUrl(shellScriptPath)
            requesterScriptFile.setText(scriptContent)
            // Quickshell Process `environment` adds variables to the inherited
            // environment; set it before starting the process.
            requester.environment = requester.extraEnvironment
            requester.command = baseCommand.concat([shellScriptPath])
            requester.running = true
        }

        stdout: SplitParser {
            onRead: data => {
                if (data.length === 0) return
                if (requester.message.thinking) requester.message.thinking = false
                try {
                    const result = requester.currentStrategy.parseResponseLine(data, requester.message)
                    if (result.functionCall) {
                        requester.message.functionCall = result.functionCall
                        root.handleFunctionCall(result.functionCall.name, result.functionCall.args, requester.message)
                    }
                    if (result.tokenUsage) {
                        root.tokenCount.input = result.tokenUsage.input
                        root.tokenCount.output = result.tokenUsage.output
                        root.tokenCount.total = result.tokenUsage.total
                    }
                    if (result.finished) {
                        requester.markDone()
                    }
                } catch (e) {
                    console.log("[AI] Could not parse response: ", e)
                    requester.message.rawContent += data
                    requester.message.content += data
                }
            }
        }

        onExited: (exitCode, exitStatus) => {
            const result = requester.currentStrategy.onRequestFinished(requester.message)
            if (result.finished) {
                requester.markDone()
            } else if (!requester.message.done) {
                requester.markDone()
            }
            if (requester.message.content.includes("API key not valid")) {
                root.addApiKeyAdvice(models[requester.message.model])
            }
        }
    }

    function shellSingleQuoteEscape(str) {
        return String(str).replace(/'/g, "'\\''")
    }

    function trimFileProtocol(str) {
        var s = typeof str === "string" ? str : String(str)
        return s.indexOf("file://") === 0 ? s.slice(7) : s
    }

    function sendUserMessage(message) {
        if (!message || message.length === 0) return
        root.addMessage(message, "user")
        requester.makeRequest()
    }

    function attachFile(filePath: string) {
        root.pendingFilePath = root.trimFileProtocol(filePath)
    }

    function regenerate(messageIndex) {
        if (messageIndex < 0 || messageIndex >= messageIDs.length) return
        const id = root.messageIDs[messageIndex]
        const message = root.messageByID[id]
        if (message.role !== "assistant") return
        for (let i = root.messageIDs.length - 1; i >= messageIndex; i--) {
            root.removeMessage(i)
        }
        requester.makeRequest()
    }

    function createFunctionOutputMessage(name, output, includeOutputInChat = true) {
        return aiMessageComponent.createObject(root, {
            "role": "user",
            "content": `[[ Output of ${name} ]]${includeOutputInChat ? ("\n\n<think>\n" + output + "\n</think>") : ""}`,
            "rawContent": `[[ Output of ${name} ]]${includeOutputInChat ? ("\n\n<think>\n" + output + "\n</think>") : ""}`,
            "functionName": name,
            "functionResponse": output,
            "thinking": false,
            "done": true,
        })
    }

    function addFunctionOutputMessage(name, output) {
        const aiMessage = createFunctionOutputMessage(name, output)
        const id = idForMessage(aiMessage)
        root.messageByID[id] = aiMessage
        root.messageIDs = [...root.messageIDs, id]
    }

    function rejectCommand(message: AiMessageData) {
        if (!message.functionPending) return
        message.functionPending = false
        addFunctionOutputMessage(message.functionName, Translation.tr("Command rejected by user"))
        requester.makeRequest()
    }

    function approveCommand(message: AiMessageData) {
        if (!message.functionPending) return
        message.functionPending = false

        const responseMessage = createFunctionOutputMessage(message.functionName, "", false)
        const id = idForMessage(responseMessage)
        root.messageByID[id] = responseMessage
        root.messageIDs = [...root.messageIDs, id]

        commandExecutionProc.message = responseMessage
        commandExecutionProc.baseMessageContent = responseMessage.content
        commandExecutionProc.shellCommand = message.functionCall.args.command
        commandExecutionProc.running = true
    }

    Process {
        id: commandExecutionProc
        property string shellCommand: ""
        property AiMessageData message
        property string baseMessageContent: ""
        command: ["bash", "-c", shellCommand]
        stdout: SplitParser {
            onRead: (output) => {
                commandExecutionProc.message.functionResponse += output + "\n\n"
                const updatedContent = commandExecutionProc.baseMessageContent + `\n\n<think>\n<tt>${commandExecutionProc.message.functionResponse}</tt>\n</think>`
                commandExecutionProc.message.rawContent = updatedContent
                commandExecutionProc.message.content = updatedContent
            }
        }
        onExited: (exitCode, exitStatus) => {
            commandExecutionProc.message.functionResponse += `[[ Command exited with code ${exitCode} (${exitStatus}) ]]\n`
            requester.makeRequest()
        }
    }

    function handleFunctionCall(name, args: var, message: AiMessageData) {
        if (name === "switch_to_search_mode") {
            root.currentTool = "search"
            root.postResponseHook = () => { root.currentTool = ShellSettings.aiTool || "functions" }
            addFunctionOutputMessage(name, Translation.tr("Switched to search mode. Continue with the user's request."))
            requester.makeRequest()
        } else if (name === "get_shell_config") {
            addFunctionOutputMessage(name, JSON.stringify(ShellSettings.payload()))
            requester.makeRequest()
        } else if (name === "set_shell_config") {
            if (!args.key || !args.value) {
                addFunctionOutputMessage(name, Translation.tr("Invalid arguments. Must provide `key` and `value`."))
                requester.makeRequest()
                return
            }
            const ok = ShellSettings.setField(args.key, args.value)
            addFunctionOutputMessage(name, ok ? (`Set ${args.key} = ${args.value}`) : (`Unknown or read-only setting: ${args.key}`))
            requester.makeRequest()
        } else if (name === "run_shell_command") {
            if (!args.command || args.command.length === 0) {
                addFunctionOutputMessage(name, Translation.tr("Invalid arguments. Must provide `command`."))
                requester.makeRequest()
                return
            }
            const contentToAppend = `\n\n**Command execution request**\n\n\`\`\`command\n${args.command}\n\`\`\``
            message.rawContent += contentToAppend
            message.content += contentToAppend
            message.functionPending = true
        } else {
            root.addMessage(Translation.tr("Unknown function call: %1").arg(name), "assistant")
        }
    }

    // --- Chat persistence ----------------------------------------------------
    function chatToJson() {
        return root.messageIDs.map(id => {
            const message = root.messageByID[id]
            return ({
                "role": message.role,
                "rawContent": message.rawContent,
                "fileMimeType": message.fileMimeType,
                "fileUri": message.fileUri,
                "localFilePath": message.localFilePath,
                "model": message.model,
                "thinking": false,
                "done": true,
                "annotations": message.annotations,
                "annotationSources": message.annotationSources,
                "functionName": message.functionName,
                "functionCall": message.functionCall,
                "functionResponse": message.functionResponse,
                "visibleToUser": message.visibleToUser,
            })
        })
    }

    FileView {
        id: chatSaveFile
        property string chatName: ""
        path: chatName.length > 0 ? `${root.chatsDir}/${chatName}.json` : ""
        blockLoading: true
        printErrors: false
    }

    function saveChat(chatName) {
        if (!chatName || chatName.trim().length === 0) return
        chatSaveFile.chatName = chatName.trim()
        chatSaveFile.setText(JSON.stringify(root.chatToJson(), null, 2))
        getSavedChats.running = true
    }

    FileView {
        id: chatLoadFile
        path: ""
        printErrors: false
        onLoaded: root.applyLoadedChat(chatLoadFile.text())
    }

    function applyLoadedChat(saveContent) {
        try {
            const saveData = JSON.parse(String(saveContent || "[]"))
            if (!Array.isArray(saveData)) return
            root.clearMessages()
            root.messageIDs = saveData.map((_, i) => i)
            for (let i = 0; i < saveData.length; i++) {
                const message = saveData[i]
                root.messageByID[i] = root.aiMessageComponent.createObject(root, {
                    "role": message.role,
                    "rawContent": message.rawContent,
                    "content": message.rawContent,
                    "fileMimeType": message.fileMimeType,
                    "fileUri": message.fileUri,
                    "localFilePath": message.localFilePath,
                    "model": message.model,
                    "thinking": false,
                    "done": true,
                    "annotations": message.annotations,
                    "annotationSources": message.annotationSources,
                    "functionName": message.functionName,
                    "functionCall": message.functionCall,
                    "functionResponse": message.functionResponse,
                    "visibleToUser": message.visibleToUser,
                })
            }
            root.messageIDs = [...root.messageIDs]
        } catch (e) {
            console.log("[AI] Could not load chat: ", e)
        } finally {
            getSavedChats.running = true
        }
    }

    function loadChat(chatName) {
        if (!chatName || chatName.trim().length === 0) return
        const file = `${root.chatsDir}/${chatName.trim()}.json`
        chatLoadFile.path = ""
        chatLoadFile.path = file
        chatLoadFile.reload()
    }
}
