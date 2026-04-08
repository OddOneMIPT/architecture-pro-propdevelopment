#!/bin/bash
# Скрипт проверки: небезопасные манифесты должны быть отклонены PodSecurity Admission
set -e

echo "=== Проверка PodSecurity Admission для namespace audit-zone ==="
echo ""

# Проверяем, что namespace существует и имеет нужные labels
echo "--- Проверка labels namespace audit-zone ---"
kubectl get namespace audit-zone --show-labels
echo ""

# Попытка создать привилегированный под (должен быть отклонён)
echo "--- Тест 1: privileged pod (должен быть ОТКЛОНЁН) ---"
if kubectl apply -f ../insecure-manifests/01-privileged-pod.yaml 2>&1; then
    echo "FAIL: Привилегированный под был создан. PodSecurity не работает!"
    kubectl delete pod pod-privileged -n audit-zone --ignore-not-found
else
    echo "PASS: Привилегированный под отклонён."
fi
echo ""

# Попытка создать под с hostPath (должен быть отклонён)
echo "--- Тест 2: hostPath pod (должен быть ОТКЛОНЁН) ---"
if kubectl apply -f ../insecure-manifests/02-hostpath-pod.yaml 2>&1; then
    echo "FAIL: Pod с hostPath был создан. PodSecurity не работает!"
    kubectl delete pod pod-hostpath -n audit-zone --ignore-not-found
else
    echo "PASS: Pod с hostPath отклонён."
fi
echo ""

# Попытка создать под от root (должен быть отклонён)
echo "--- Тест 3: root user pod (должен быть ОТКЛОНЁН) ---"
if kubectl apply -f ../insecure-manifests/03-root-user-pod.yaml 2>&1; then
    echo "FAIL: Pod с root user был создан. PodSecurity не работает!"
    kubectl delete pod pod-root-user -n audit-zone --ignore-not-found
else
    echo "PASS: Pod с root user отклонён."
fi
echo ""

echo "=== Проверка PodSecurity Admission завершена ==="
