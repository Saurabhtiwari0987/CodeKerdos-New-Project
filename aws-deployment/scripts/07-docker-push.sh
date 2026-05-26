#!/bin/bash
# ============================================================
# STEP 7 — Build Docker Images & Push to DockerHub
# Run this from your local machine (WSL/Ubuntu)
# ============================================================
source ./00-variables.sh

echo "============================================="
echo " CodeKerdos — Docker Build & Push"
echo "============================================="

VERSION=${1:-"1.0.0"}
echo "Building version: $VERSION"

# Login to DockerHub
echo ""
echo "=== Logging in to DockerHub ==="
docker login -u $DOCKERHUB_USERNAME

SERVICES=(api-gateway auth-service user-service product-service order-service notification-service recommendation-service)

for svc in "${SERVICES[@]}"; do
  IMAGE="${DOCKERHUB_USERNAME}/codekerdos-${svc}"
  echo ""
  echo "=== Building: $svc ==="
  echo "    Image:   $IMAGE:$VERSION"

  cd /path/to/codekerdos/$svc

  # Build
  docker build \
    --platform linux/amd64 \
    -t $IMAGE:$VERSION \
    -t $IMAGE:latest \
    --label "project=codekerdos" \
    --label "version=$VERSION" \
    --label "service=$svc" \
    .

  if [ $? -eq 0 ]; then
    echo "  ✅ Built $IMAGE:$VERSION"
  else
    echo "  ❌ Build failed for $svc"
    exit 1
  fi

  # Push
  docker push $IMAGE:$VERSION
  docker push $IMAGE:latest
  echo "  ✅ Pushed $IMAGE"

  cd -
done

# Frontend
echo ""
echo "=== Building: frontend ==="
cd /path/to/codekerdos/frontend

docker build \
  --platform linux/amd64 \
  -t ${DOCKERHUB_USERNAME}/codekerdos-frontend:$VERSION \
  -t ${DOCKERHUB_USERNAME}/codekerdos-frontend:latest \
  .

docker push ${DOCKERHUB_USERNAME}/codekerdos-frontend:$VERSION
docker push ${DOCKERHUB_USERNAME}/codekerdos-frontend:latest
echo "  ✅ Frontend pushed"

echo ""
echo "============================================="
echo " All images pushed to DockerHub!"
echo "============================================="
echo ""
echo "Images:"
for svc in "${SERVICES[@]}" frontend; do
  echo "  docker.io/$DOCKERHUB_USERNAME/codekerdos-$svc:$VERSION"
done

echo ""
echo "To pull on EC2:"
echo "  docker pull $DOCKERHUB_USERNAME/codekerdos-api-gateway:latest"
