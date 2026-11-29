output "events_url" {
  description = "HTTPS endpoint for submitting telemetry"
  value       = "${aws_apigatewayv2_api.events.api_endpoint}/events"
}
