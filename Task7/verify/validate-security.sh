#!/bin/bash
# Скрипт проверки: безопасные манифесты должны проходить валидацию
set -e

echo "=== Проверка безопасных манифестов в namespace audit-zone ==="
echo ""

# Создание namespace (если не существует)
kubectl apply -f ../01-create-namespace.yaml

# Проверка безопасных манифестов
echo "--- Тест 1: secure pod 01 (должен быть ПРИНЯТ) ---"
if kubectl apply -f ../secure-manifests/01-secure.yaml 2>&1; then
    echo "PASS: Безопасный под 01 создан успешно."
else
    echo "FAIL: Безопасный под 01 отклонён!"
fi
echo ""

echo "--- Тест 2: secure pod 02 (должен быть ПРИНЯТ) ---"
if kubectl apply -f ../secure-manifests/02-secure.yaml 2>&1; then
    echo "PASS: Безопасный под 02 создан успешно."
else
    echo "FAIL: Безопасный под 02 отклонён!"
fi
echo ""

echo "--- Тест 3: secure pod 03 (должен быть ПРИНЯТ) ---"
if kubectl apply -f ../secure-manifests/03-secure.yaml 2>&1; then
    echo "PASS: Безопасный под 03 создан успешно."
else
    echo "FAIL: Безопасный под 03 отклонён!"
fi
echo ""

# Проверка состояния подов
echo "--- Состояние подов в audit-zone ---"
kubectl get pods -n audit-zone
echo ""

# Проверка Gatekeeper constraints
echo "--- Статус Gatekeeper constraints ---"
kubectl get constraints 2>/dev/null || echo "(Gatekeeper не установлен или constraints не применены)"
echo ""

# Очистка
echo "--- Очистка тестовых подов ---"
kubectl delete pod pod-secure-1 pod-secure-2 pod-secure-3 -n audit-zone --ignore-not-found

echo ""
echo "=== Проверка завершена ==="
