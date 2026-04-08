#!/bin/bash
# Скрипт фильтрации audit.log для обнаружения подозрительных событий
# Использование: ./filter-audit.sh audit.log
# Результат сохраняется в audit-extract.json
#
# Audit log получается из stdout apiserver:
#   kubectl logs kube-apiserver-minikube -n kube-system | grep '"kind":"Event"' > audit.log

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
AUDIT_LOG="${1:-$SCRIPT_DIR/audit.log}"
OUTPUT="$SCRIPT_DIR/audit-extract.json"

if [ ! -f "$AUDIT_LOG" ]; then
    echo "Файл $AUDIT_LOG не найден."
    echo "Экспортируйте audit.log из Minikube:"
    echo "  kubectl logs kube-apiserver-minikube -n kube-system | grep '\"kind\":\"Event\"' > $SCRIPT_DIR/audit.log"
    exit 1
fi

if ! command -v jq &>/dev/null; then
    echo "Ошибка: jq не установлен."
    exit 1
fi

echo "=== Фильтрация подозрительных событий из $AUDIT_LOG ==="
echo ""

# Фильтруем только завершённые запросы (ResponseComplete), чтобы избежать дублей
STAGE_FILTER='select(.stage=="ResponseComplete")'

# 1. Доступ к secrets (включая impersonation)
echo "--- 1. Доступ к secrets ---"
jq "$STAGE_FILTER | select(.objectRef.resource==\"secrets\" and .verb==\"get\")" "$AUDIT_LOG" 2>/dev/null | head -80
echo ""

# 2. kubectl exec в чужих подах (exec использует verb=get с subresource=exec и код 101)
echo "--- 2. kubectl exec в чужих подах ---"
jq 'select(.objectRef.subresource=="exec")' "$AUDIT_LOG" 2>/dev/null | head -80
echo ""

# 3. Создание привилегированных подов
echo "--- 3. Привилегированные поды ---"
jq "$STAGE_FILTER | select(.objectRef.resource==\"pods\" and .verb==\"create\" and .requestObject.spec.containers[0].securityContext.privileged==true)" "$AUDIT_LOG" 2>/dev/null | head -80
echo ""

# 4. Создание RoleBinding с правами cluster-admin
# NB: rolebindings в audit-policy попадают под Metadata level (группа rbac.authorization.k8s.io),
#     поэтому requestObject может отсутствовать — ищем также по objectRef.name
echo "--- 4. Эскалация привилегий (RoleBinding -> cluster-admin) ---"
jq "$STAGE_FILTER | select(.objectRef.resource==\"rolebindings\" and .verb==\"create\" and ((.requestObject.roleRef.name==\"cluster-admin\") or (.objectRef.name==\"escalate-binding\")))" "$AUDIT_LOG" 2>/dev/null | head -80
echo ""

# 5. Попытки удаления audit-policy / действия с impersonation
echo "--- 5. Действия с impersonation (включая попытку удаления audit-policy) ---"
jq "$STAGE_FILTER | select(.impersonatedUser != null)" "$AUDIT_LOG" 2>/dev/null | head -80
echo ""

# === Формирование общей выжимки подозрительных событий ===
echo "=== Формирование $OUTPUT ==="

jq -s '[
  # Доступ к secrets
  (.[] | select(.stage=="ResponseComplete" and .objectRef.resource=="secrets" and .verb=="get")),
  # kubectl exec (subresource exec, финальная стадия)
  (.[] | select(.stage=="ResponseComplete" and .objectRef.subresource=="exec")),
  # Привилегированные поды (исключаем системные контроллеры)
  (.[] | select(.stage=="ResponseComplete" and .objectRef.resource=="pods" and .verb=="create" and .requestObject.spec.containers[0].securityContext.privileged==true and (.user.username | startswith("system:") | not))),
  # Эскалация через RoleBinding (Metadata level — requestObject может отсутствовать)
  (.[] | select(.stage=="ResponseComplete" and .objectRef.resource=="rolebindings" and .verb=="create" and ((.requestObject.roleRef.name=="cluster-admin") or (.objectRef.name=="escalate-binding")))),
  # Все действия с impersonation (включая попытку удаления audit-policy --as=admin)
  (.[] | select(.stage=="ResponseComplete" and .impersonatedUser != null))
] | unique_by(.auditID)' "$AUDIT_LOG" > "$OUTPUT" 2>/dev/null

EVENT_COUNT=$(jq length "$OUTPUT" 2>/dev/null || echo "0")
echo "Найдено подозрительных событий: $EVENT_COUNT"
echo "Результат сохранён в $OUTPUT"
