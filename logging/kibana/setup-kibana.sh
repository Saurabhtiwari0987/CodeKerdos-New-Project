#!/bin/bash
# ============================================================
# Kibana Setup — Index Patterns + Saved Searches
# Run after Kibana is healthy
# ============================================================

KIBANA_HOST="http://localhost:5601"
ES_HOST="http://localhost:9200"

echo "=== Waiting for Kibana ==="
until curl -s "$KIBANA_HOST/api/status" | grep -q '"level":"available"'; do
  echo "⏳ Waiting for Kibana..."
  sleep 10
done
echo "✅ Kibana is ready"

echo ""
echo "=== Creating Index Patterns ==="

# All logs
curl -s -X POST "$KIBANA_HOST/api/saved_objects/index-pattern/codekerdos-all" \
  -H "kbn-xsrf: true" \
  -H "Content-Type: application/json" \
  -d '{
    "attributes": {
      "title": "codekerdos-*",
      "timeFieldName": "@timestamp"
    }
  }'
echo "  ✅ codekerdos-* (all logs)"

# Errors only
curl -s -X POST "$KIBANA_HOST/api/saved_objects/index-pattern/codekerdos-errors" \
  -H "kbn-xsrf: true" \
  -H "Content-Type: application/json" \
  -d '{
    "attributes": {
      "title": "codekerdos-errors-*",
      "timeFieldName": "@timestamp"
    }
  }'
echo "  ✅ codekerdos-errors-* (errors only)"

echo ""
echo "=== Creating Saved Searches ==="

# Error logs search
curl -s -X POST "$KIBANA_HOST/api/saved_objects/search/codekerdos-errors-search" \
  -H "kbn-xsrf: true" \
  -H "Content-Type: application/json" \
  -d '{
    "attributes": {
      "title": "CodeKerdos — Error Logs",
      "description": "All ERROR and FATAL level logs across services",
      "hits": 0,
      "columns": ["@timestamp", "service", "level", "message", "error"],
      "sort": [["@timestamp", "desc"]],
      "kibanaSavedObjectMeta": {
        "searchSourceJSON": "{\"index\":\"codekerdos-all\",\"query\":{\"query_string\":{\"query\":\"level:(ERROR OR FATAL)\"}},\"filter\":[]}"
      }
    }
  }'
echo "  ✅ Error logs saved search"

# Auth service logs
curl -s -X POST "$KIBANA_HOST/api/saved_objects/search/codekerdos-auth-search" \
  -H "kbn-xsrf: true" \
  -H "Content-Type: application/json" \
  -d '{
    "attributes": {
      "title": "CodeKerdos — Auth Logs",
      "columns": ["@timestamp", "level", "message", "userId"],
      "sort": [["@timestamp", "desc"]],
      "kibanaSavedObjectMeta": {
        "searchSourceJSON": "{\"index\":\"codekerdos-all\",\"query\":{\"query_string\":{\"query\":\"service:auth-service\"}},\"filter\":[]}"
      }
    }
  }'
echo "  ✅ Auth service saved search"

# Order events
curl -s -X POST "$KIBANA_HOST/api/saved_objects/search/codekerdos-orders-search" \
  -H "kbn-xsrf: true" \
  -H "Content-Type: application/json" \
  -d '{
    "attributes": {
      "title": "CodeKerdos — Order Events",
      "columns": ["@timestamp", "message", "userId", "orderId"],
      "sort": [["@timestamp", "desc"]],
      "kibanaSavedObjectMeta": {
        "searchSourceJSON": "{\"index\":\"codekerdos-all\",\"query\":{\"query_string\":{\"query\":\"service:order-service\"}},\"filter\":[]}"
      }
    }
  }'
echo "  ✅ Order events saved search"

echo ""
echo "=== Kibana Setup Complete ==="
echo ""
echo "  Open Kibana:          http://localhost:5601"
echo "  Discover (all logs):  http://localhost:5601/app/discover"
echo "  Index patterns:       http://localhost:5601/app/management/kibana/indexPatterns"
echo ""
echo "  Useful KQL queries:"
echo '    level : "ERROR"                          → All errors'
echo '    service : "auth-service"                 → Auth logs only'
echo '    service : "order-service" AND message : "Kafka"  → Kafka events'
echo '    level : "ERROR" AND service : "product-service"  → Product errors'
