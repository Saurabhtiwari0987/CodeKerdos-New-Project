#!/bin/bash
# CodeKerdos — AWS Manual Deployment
# Phase 6 Master Script
# Run each section step by step — DO NOT run all at once

# ============================================================
# VARIABLES — Edit these before running
# ============================================================
export AWS_REGION="ap-south-1"          # Mumbai (closest to Bihar)
export AWS_ACCOUNT_ID="123456789012"     # Replace with your account ID
export KEY_PAIR_NAME="codekerdos-key"
export PROJECT="codekerdos"
export ENV="prod"

# DockerHub
export DOCKERHUB_USERNAME="your-dockerhub-username"

echo "Variables set for region: $AWS_REGION"
