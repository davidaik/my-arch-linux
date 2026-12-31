import QtQuick

// Base API strategy interface (dots-hyprland services/ai/ApiStrategy.qml,
// D-215). Concrete strategies implement the streaming request/parse pipeline.
QtObject {
    function buildEndpoint(model: AiModel): string { throw new Error("Not implemented") }
    function buildRequestData(model: AiModel, messages, systemPrompt: string, temperature: real, tools: list<var>, filePath: string) { throw new Error("Not implemented") }
    function buildAuthorizationHeader(apiKeyEnvVarName: string): string { throw new Error("Not implemented") }
    function parseResponseLine(line: string, message: AiMessageData) { throw new Error("Not implemented") }
    function onRequestFinished(message: AiMessageData): var { return {} }
    function reset() { }
    function buildScriptFileSetup(filePath) { return "" }
    function finalizeScriptContent(scriptContent: string): string { return scriptContent }

    // Small local helpers (dots CF.FileUtils / CF.StringUtils equivalents).
    function trimFileProtocol(str) {
        var s = typeof str === "string" ? str : String(str)
        return s.indexOf("file://") === 0 ? s.slice(7) : s
    }

    function shellSingleQuoteEscape(str) {
        return String(str).replace(/'/g, "'\\''")
    }
}
