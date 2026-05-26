#!/bin/bash
# ============================================================
# Elasticsearch Setup — Index Templates + ILM Policies
# Run once after Elasticsearch is healthy
# ============================================================

ES_HOST="http://localhost:9200"

echo "=== Waiting for Elasticsearch ==="
until curl -s "$ES_HOST/_cluster/health" | grep -q '"status":"green\|yellow"'; do
  echo "⏳ Waiting..."
  sleep 5
done
echo "✅ Elasticsearch is ready"

echo ""
echo "=== Creating ILM Policy (30 day retention) ==="
curl -s -X PUT "$ES_HOST/_ilm/policy/codekerdos-policy" \
  -H "Content-Type: application/json" \
  -d '{
    "policy": {
      "phases": {
        "hot": {
          "actions": {
            "rollover": {
              "max_size": "10gb",
              "max_age": "1d"
            }
          }
        },
        "warm": {
          "min_age": "7d",
          "actions": {
            "shrink": { "number_of_shards": 1 },
            "forcemerge": { "max_num_segments": 1 }
          }
        },
        "delete": {
          "min_age": "30d",
          "actions": { "delete": {} }
        }
      }
    }
  }'
echo "✅ ILM Policy created"

echo ""
echo "=== Creating Index Template ==="
curl -s -X PUT "$ES_HOST/_index_template/codekerdos-template" \
  -H "Content-Type: application/json" \
  -d '{
    "index_patterns": ["codekerdos-*"],
    "template": {
      "settings": {
        "number_of_shards": 1,
        "number_of_replicas": 1,
        "index.lifecycle.name": "codekerdos-policy",
        "index.lifecycle.rollover_alias": "codekerdos"
      },
      "mappings": {
        "properties": {
          "@timestamp":  { "type": "date" },
          "level":       { "type": "keyword" },
          "service":     { "type": "keyword" },
          "message":     { "type": "text", "fields": { "keyword": { "type": "keyword", "ignore_above": 512 } } },
          "environment": { "type": "keyword" },
          "project":     { "type": "keyword" },
          "userId":      { "type": "keyword" },
          "error":       { "type": "text" },
          "stack":       { "type": "text" },
          "duration":    { "type": "long" },
          "statusCode":  { "type": "integer" },
          "method":      { "type": "keyword" },
          "path":        { "type": "keyword" }
        }
      }
    }
  }'
echo "✅ Index template created"

echo ""
echo "=== Creating initial indices ==="
SERVICES="api-gateway auth-service user-service product-service order-service notification-service recommendation-service errors system"
for svc in $SERVICES; do
  curl -s -X PUT "$ES_HOST/codekerdos-${svc}-$(date +%Y.%m.%d)" \
    -H "Content-Type: application/json" \
    -d '{"settings": {"number_of_shards": 1, "number_of_replicas": 1}}'
  echo "  ✅ codekerdos-${svc}-$(date +%Y.%m.%d)"
done

echo ""
echo "=== Elasticsearch Setup Complete ==="
echo "  Indices: GET $ES_HOST/_cat/indices/codekerdos-*?v"
echo "  ILM:     GET $ES_HOST/_ilm/policy/codekerdos-policy"
