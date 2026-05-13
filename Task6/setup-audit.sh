#!/bin/bash
# Скрипт настройки Minikube с включённым Kubernetes Audit Logging
# Файл audit-policy.yaml подкладывается в ~/.minikube/files/etc/ssl/certs/,
# откуда minikube автоматически копирует его в VM до запуска kubeadm.
# Ref: https://minikube.sigs.k8s.io/docs/tutorials/audit-policy/
#
# Использование: ./setup-audit.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
AUDIT_POLICY="$SCRIPT_DIR/audit-policy.yaml"
MINIKUBE_FILES_DIR="$HOME/.minikube/files/etc/ssl/certs"
AUDIT_POLICY_PATH="/etc/ssl/certs/audit-policy.yaml"

# --- Проверка зависимостей ---
for cmd in minikube kubectl; do
  if ! command -v "$cmd" &>/dev/null; then
    echo "Ошибка: $cmd не установлен."
    exit 1
  fi
done

if [ ! -f "$AUDIT_POLICY" ]; then
  echo "Ошибка: файл $AUDIT_POLICY не найден."
  exit 1
fi

# --- Подготовка: копируем audit-policy в файловый оверлей minikube ---
echo ">>> Копирование audit-policy.yaml в $MINIKUBE_FILES_DIR ..."
mkdir -p "$MINIKUBE_FILES_DIR"
cp "$AUDIT_POLICY" "$MINIKUBE_FILES_DIR/audit-policy.yaml"

# --- Удаляем старый кластер для чистого старта ---
echo ">>> Удаление старого кластера (если есть)..."
minikube delete 2>/dev/null || true

# --- Запуск кластера с audit-конфигурацией ---
echo ">>> Запуск кластера с audit logging..."
minikube start \
  --extra-config=apiserver.audit-policy-file=$AUDIT_POLICY_PATH \
  --extra-config=apiserver.audit-log-path=-

# --- Проверка ---
echo ""
echo ">>> Проверка конфигурации..."

echo "  Audit policy:"
minikube ssh -- cat $AUDIT_POLICY_PATH >/dev/null 2>&1 \
  && echo "    OK — файл найден" \
  || echo "    ОШИБКА: файл не найден внутри minikube"

echo "  API Server audit-флаги:"
kubectl get pods -n kube-system -l component=kube-apiserver \
  -o jsonpath='{.items[0].spec.containers[0].command}' 2>/dev/null \
  | tr ',' '\n' | grep -i audit \
  || echo "    Флаги аудита не обнаружены (проверьте вручную)"

echo "  Audit log (проверка вывода):"
kubectl logs kube-apiserver-minikube -n kube-system 2>/dev/null \
  | grep -c audit.k8s.io/v1 \
  | xargs -I{} echo "    OK — {} audit-записей в логе" \
  || echo "    Лог пока пуст (появится после первых API-запросов)"

echo ""
echo "=== Minikube с audit logging настроен ==="
echo ""
echo "Следующий шаг — запустите симуляцию инцидентов:"
echo "  sh $SCRIPT_DIR/simulate-incident.sh"
echo ""
echo "После симуляции экспортируйте audit.log:"
echo "  kubectl logs kube-apiserver-minikube -n kube-system | grep '\"kind\":\"Event\"' > $SCRIPT_DIR/audit.log"
