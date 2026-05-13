#!/bin/bash
# Скрипт развёртывания 4 сервисов с метками в одном namespace
# Для корректной валидации scripts необходим запушенный кластер minikube
set -e

# Создание namespace
kubectl create namespace propdevelopment --dry-run=client -o yaml | kubectl apply -f -

# Развёртывание сервисов с метками
echo "=== Развёртывание front-end-app ==="
kubectl run front-end-app --image=nginx --labels role=front-end --expose --port 80 -n propdevelopment

echo "=== Развёртывание back-end-api-app ==="
kubectl run back-end-api-app --image=nginx --labels role=back-end-api --expose --port 80 -n propdevelopment

echo "=== Развёртывание admin-front-end-app ==="
kubectl run admin-front-end-app --image=nginx --labels role=admin-front-end --expose --port 80 -n propdevelopment

echo "=== Развёртывание admin-back-end-api-app ==="
kubectl run admin-back-end-api-app --image=nginx --labels role=admin-back-end-api --expose --port 80 -n propdevelopment

echo ""
echo "=== Проверка развёрнутых сервисов ==="
kubectl get pods -n propdevelopment --show-labels
kubectl get svc -n propdevelopment
