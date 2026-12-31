import QtQuick

// An AI model representation (dots-hyprland services/ai/AiModel.qml, D-215).
// - name: friendly name
// - icon: bundled icon name under assets/icons (e.g. google-gemini-symbolic)
// - description: model description shown in the picker/status
// - endpoint / model: API endpoint and model code
// - requires_key / key_id: whether an API key is required and its keyring slot
// - key_get_link / key_get_description: how to obtain the key
// - api_format: "openai" | "gemini" | "mistral"
// - extraParams: extra JSON parameters merged into the request body
QtObject {
    property string name
    property string icon
    property string description
    property string homepage
    property string endpoint
    property string model
    property bool requires_key: true
    property string key_id
    property string key_get_link
    property string key_get_description
    property string api_format: "openai"
    property var tools
    property var extraParams: ({})
}
