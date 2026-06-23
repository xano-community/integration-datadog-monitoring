function "datadog_send_event" {
  description = "Submit a custom event to Datadog"
  input {
    text title { description = "Event title" }
    text text { description = "Event body text (supports Markdown, max 4000 chars)" }
    text alert_type?="info" { description = "Alert type: error, warning, info, success" }
    text priority?="normal" { description = "Priority: normal or low" }
    json tags? { description = "Array of tag strings (e.g. ['env:production', 'service:web'])" }
    text source_type_name? { description = "Source type name (e.g. nagios, jenkins, my_apps)" }
  }
  stack {
    var $params {
      value = {
        title: $input.title,
        text: $input.text,
        alert_type: $input.alert_type,
        priority: $input.priority
      }
    }
    var.update $params { value = $params|set_ifnotempty:"tags":$input.tags }
    var.update $params { value = $params|set_ifnotempty:"source_type_name":$input.source_type_name }

    api.request {
      url = "https://api.datadoghq.com/api/v1/events"
      method = "POST"
      headers = ["DD-API-KEY: " ~ $env.DATADOG_API_KEY, "Content-Type: application/json"]
      params = $params
      mock = {
        "sends event successfully": { response: { status: 202, result: { status: "ok", event: { id: 1234567890, title: "Deploy completed", text: "Deployed v2.1.0 to production" } } } }
      }
    } as $api_result

    precondition ($api_result.response.status == 202) {
      error_type = "standard"
      error = "Datadog API error: " ~ ($api_result.response.result|json_encode)
    }

    var $result { value = $api_result.response.result }
  }
  response = $result

  test "sends event successfully" {
    input = { title: "Deploy completed", text: "Deployed v2.1.0 to production", tags: ["env:production"] }
    expect.to_equal ($response.status) { value = "ok" }
    expect.to_not_be_null ($response.event)
  }
}