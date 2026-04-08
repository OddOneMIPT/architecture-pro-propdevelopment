#!/bin/bash
# Скрипт привязки пользователей к ролям (RoleBinding / ClusterRoleBinding)
# Связывает пользователей, созданных в create-users.sh, с ролями из create-roles.sh

set -e

# === 1. DevOps-инженер домена продаж -> namespace-admin в namespace sales ===
echo "=== Привязка devops-sales -> namespace-admin (sales) ==="
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: devops-sales-namespace-admin
  namespace: sales
subjects:
  - kind: User
    name: devops-sales
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: namespace-admin
  apiGroup: rbac.authorization.k8s.io
EOF

# === 2. Разработчик домена продаж -> developer в namespace sales ===
echo "=== Привязка dev-sales -> developer (sales) ==="
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: dev-sales-developer
  namespace: sales
subjects:
  - kind: User
    name: dev-sales
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: developer
  apiGroup: rbac.authorization.k8s.io
EOF

# === 3. Специалист по ИБ -> security-auditor (ClusterRoleBinding — все namespace) ===
echo "=== Привязка security-officer -> security-auditor (cluster-wide) ==="
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: security-officer-auditor
subjects:
  - kind: User
    name: security-officer
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: security-auditor
  apiGroup: rbac.authorization.k8s.io
EOF

# === 4. Бизнес-аналитик -> viewer в namespace sales ===
echo "=== Привязка analyst-sales -> viewer (sales) ==="
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: analyst-sales-viewer
  namespace: sales
subjects:
  - kind: User
    name: analyst-sales
    apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: viewer
  apiGroup: rbac.authorization.k8s.io
EOF

# === Проверка привязок ===
echo ""
echo "=== Проверка привязок ==="
echo "--- RoleBindings в namespace sales ---"
kubectl get rolebindings -n sales
echo ""
echo "--- ClusterRoleBindings (custom) ---"
kubectl get clusterrolebinding security-officer-auditor

# === Проверка прав пользователей ===
echo ""
echo "=== Проверка прав пользователей ==="
echo "devops-sales может создавать deployments в sales:"
kubectl auth can-i create deployments -n sales --as=devops-sales

echo "dev-sales может просматривать pods в sales:"
kubectl auth can-i get pods -n sales --as=dev-sales

echo "dev-sales НЕ может просматривать secrets в sales:"
kubectl auth can-i get secrets -n sales --as=dev-sales

echo "security-officer может просматривать secrets в sales:"
kubectl auth can-i get secrets -n sales --as=security-officer

echo "security-officer НЕ может удалять pods в sales:"
kubectl auth can-i delete pods -n sales --as=security-officer

echo "analyst-sales может просматривать pods в sales:"
kubectl auth can-i get pods -n sales --as=analyst-sales

echo "analyst-sales НЕ может создавать pods в sales:"
kubectl auth can-i create pods -n sales --as=analyst-sales
