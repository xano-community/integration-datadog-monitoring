function "datadog_send_metric" {
  description = "Submit custom metrics to Datadog"
  input {
    text metric { description = "Metric name (e.g. custom.app.request_count)" }
    decimal value { description = "Metric value" }
    text type?="gauge" { description = "Metric type: gauge, rate, or count" }
    json tags? { description = "Array of tag strings (e.g. ['env:production'])" }
    text host? { description = "Host name associated with the metric" }
    int timestamp? { description = "Unix timestamp for the metric (defaults to now)" }
  }
  stack {
    var $metric_obj {
      value = {
        metric: $input.metric,
        points: [[now, $input.value]],
        type: $input.type
      }
    }
    conditional {
      if ($input.timestamp != null) {
        var.update $metric_obj { value = $metric_obj|set:"points":[[$input.timestamp, $input.value]] }
      }
    }
    var.update $metric_obj { value = $metric_obj|set_ifnotempty:"tags":$input.tags }
    var.update $metric_obj { value = $metric_obj|set_ifnotempty:"host":$input.host }

    api.request {
      url = "https://api.datadoghq.com/api/v1/series"
      method = "POST"
      headers = ["DD-API-KEY: " ~ $env.DATADOG_API_KEY, "Content-Type: application/json"]
      params = { series: [$metric_obj] }
      mock = {
        "sends metric successfully": { response: { status: 202, result: { status: "ok" } } }
      }
    } as $api_result

    precondition ($api_result.response.status == 202) {
      error_type = "standard"
      error = "Datadog API error: " ~ ($api_result.response.result|json_encode)
    }

    var $result { value = $api_result.response.result }
  }
  response = $result

  test "sends metric successfully" {
    input = { metric: "custom.app.request_count", value: 42.0, tags: ["env:production"] }
    expect.to_equal ($response.status) { value = "ok" }
  }
}