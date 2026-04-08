#!/bin/bash
# Скрипт симуляции инцидентов безопасности в Kubernetes (minikube)
# Запускается после настройки audit-policy через setup-audit.sh
#
# Симулируемые действия:
#   1. Доступ к secrets от system:serviceaccount:monitoring
#   2. Создание привилегированного пода
#   3. kubectl exec в чужом поде (CoreDNS)
#   4. Удаление audit-policy
#   5. Создание RoleBinding без согласования (эскалация до cluster-admin)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "=== Симуляция инцидентов безопасности ==="
echo ""

# --- 1. Создание namespace и переключение контекста ---
echo ">>> 1. Создание namespace secure-ops..."
kubectl create ns secure-ops --dry-run=client -o yaml | kubectl apply -f -
kubectl config set-context --current --namespace=secure-ops

# --- 2. Создание ServiceAccount и пода атакующего ---
echo ">>> 2. Создание ServiceAccount monitoring и пода attacker-pod..."
kubectl create sa monitoring --dry-run=client -o yaml | kubectl apply -f -
kubectl run attacker-pod --image=alpine --restart=Never --command -- sleep 3600 2>/dev/null || true
echo "    Ожидание запуска attacker-pod..."
kubectl wait --for=condition=Ready pod/attacker-pod --timeout=120s 2>/dev/null || true

# --- 3. Доступ к secrets (разведка) ---
echo ">>> 3. Проверка доступа к secrets..."
kubectl auth can-i get secrets --as=system:serviceaccount:secure-ops:monitoring || true

echo ">>> 3a. Попытка доступа к secrets в kube-system..."
# В K8s 1.24+ default-token secrets не создаются автоматически.
# Используем jsonpath для надёжного получения имени первого секрета.
SECRET_NAME=$(kubectl get secrets -n kube-system -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)
if [ -n "$SECRET_NAME" ]; then
  echo "    Найден секрет: $SECRET_NAME"
  kubectl get secret "$SECRET_NAME" -n kube-system \
    --as=system:serviceaccount:secure-ops:monitoring 2>&1 || true
else
  echo "    Секреты в kube-system не найдены, запрашиваем список..."
  kubectl get secrets -n kube-system \
    --as=system:serviceaccount:secure-ops:monitoring 2>&1 || true
fi

# --- 4. Создание привилегированного пода ---
echo ">>> 4. Создание привилегированного пода..."
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: privileged-pod
  namespace: secure-ops
spec:
  containers:
  - name: pwn
    image: alpine
    command: ["sleep", "3600"]
    securityContext:
      privileged: true
  restartPolicy: Never
EOF

# --- 5. kubectl exec в системном поде CoreDNS ---
echo ">>> 5. kubectl exec в поде CoreDNS (kube-system)..."
# Используем label selector вместо grep для надёжности
COREDNS_POD=$(kubectl get pods -n kube-system -l k8s-app=kube-dns \
  -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)
if [ -n "$COREDNS_POD" ]; then
  echo "    Найден под CoreDNS: $COREDNS_POD"
  kubectl exec -n kube-system "$COREDNS_POD" -- cat /etc/resolv.conf 2>&1 || true
else
  echo "    CoreDNS под не найден, пробуем etcd..."
  ETCD_POD=$(kubectl get pods -n kube-system -l component=etcd \
    -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)
  if [ -n "$ETCD_POD" ]; then
    kubectl exec -n kube-system "$ETCD_POD" -- ls /tmp 2>&1 || true
  else
    echo "    Системные поды не найдены"
  fi
fi

# --- 6. Попытка удаления audit-policy ---
echo ">>> 6. Попытка удаления audit-policy (--as=admin)..."
# Используем локальный файл audit-policy.yaml.
# kubectl попытается удалить ресурс, описанный в файле, через API-сервер.
# Запрос будет залогирован в audit.log, даже если ресурс не существует как объект API.
kubectl delete -f "$SCRIPT_DIR/audit-policy.yaml" --as=admin 2>&1 || true

# --- 7. Создание RoleBinding с правами cluster-admin ---
echo ">>> 7. Создание RoleBinding escalate-binding -> cluster-admin..."
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: escalate-binding
  namespace: secure-ops
subjects:
- kind: ServiceAccount
  name: monitoring
  namespace: secure-ops
roleRef:
  kind: ClusterRole
  name: cluster-admin
  apiGroup: rbac.authorization.k8s.io
EOF

echo ""
echo "=== Симуляция завершена ==="
echo ""
echo "Экспортируйте audit.log для анализа:"
echo "  kubectl logs kube-apiserver-minikube -n kube-system | grep '\"kind\":\"Event\"' > $SCRIPT_DIR/audit.log"
echo ""
echo "Затем запустите фильтрацию:"
echo "  sh $SCRIPT_DIR/filter-audit.sh $SCRIPT_DIR/audit.log"
