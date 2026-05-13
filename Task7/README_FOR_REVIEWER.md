# Task7: Аудит и обеспечение соответствия политике безопасности контейнеров

## Структура файлов

```
Task7/
├── 01-create-namespace.yaml          # Namespace audit-zone с PodSecurity restricted
├── insecure-manifests/                # Небезопасные манифесты (должны быть отклонены)
│   ├── 01-privileged-pod.yaml         #   privileged: true
│   ├── 02-hostpath-pod.yaml           #   hostPath volume
│   └── 03-root-user-pod.yaml          #   runAsUser: 0
├── secure-manifests/                  # Исправленные безопасные манифесты
│   ├── 01-secure.yaml                 #   Исправлен: без privileged, runAsNonRoot, readOnlyRootFilesystem
│   ├── 02-secure.yaml                 #   Исправлен: без hostPath, используется emptyDir
│   └── 03-secure.yaml                 #   Исправлен: runAsUser: 1000, runAsNonRoot: true
├── gatekeeper/
│   ├── constraint-templates/          # OPA Gatekeeper ConstraintTemplate (правила на Rego)
│   │   ├── privileged.yaml            #   Запрет privileged: true
│   │   ├── hostpath.yaml              #   Запрет hostPath volumes
│   │   └── runasnonroot.yaml          #   Требование runAsNonRoot + readOnlyRootFilesystem
│   └── constraints/                   # Применение constraints к namespace audit-zone
│       ├── privileged.yaml
│       ├── hostpath.yaml
│       └── runasnonroot.yaml
├── verify/
│   ├── verify-admission.sh            # Проверка: insecure поды отклоняются
│   └── validate-security.sh           # Проверка: secure поды проходят валидацию
├── audit-policy.yaml                  # Kubernetes audit policy для audit-zone
└── README_FOR_REVIEWER.md             # Этот файл
```

## Как запустить

### 1. Запуск Minikube с audit-policy

```bash
minikube start \
  --extra-config=apiserver.audit-policy-file=/etc/ssl/certs/audit-policy.yaml \
  --extra-config=apiserver.audit-log-path=-
```

Предварительно скопируйте `audit-policy.yaml` в `~/.minikube/files/etc/ssl/certs`:
```bash
cp audit-policy.yaml ~/.minikube/files/etc/ssl/certs
```

### 2. Создание namespace

```bash
kubectl apply -f 01-create-namespace.yaml
```

### 3. Проверка PodSecurity Admission

```bash
cd verify
bash verify-admission.sh
```

Ожидаемый результат: все три insecure-манифеста отклонены.

### 4. Проверка secure-манифестов

```bash
bash validate-security.sh
```

Ожидаемый результат: все три secure-манифеста приняты.

### 5. Установка OPA Gatekeeper

```bash
kubectl apply -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper/release-3.14/deploy/gatekeeper.yaml
```

Дождитесь готовности:
```bash
kubectl wait --for=condition=ready pod -l control-plane=controller-manager -n gatekeeper-system --timeout=120s
cd ..
```

### 6. Применение Gatekeeper правил

```bash
# Сначала ConstraintTemplates
kubectl apply -f gatekeeper/constraint-templates/

# Затем Constraints (после того как templates будут Ready)
sleep 10
kubectl apply -f gatekeeper/constraints/
```

### 7. Проверка Gatekeeper

```bash
# Попытка создать insecure-поды (должны быть отклонены Gatekeeper)
kubectl apply -f insecure-manifests/01-privileged-pod.yaml  # Отклонён
kubectl apply -f insecure-manifests/02-hostpath-pod.yaml    # Отклонён
kubectl apply -f insecure-manifests/03-root-user-pod.yaml   # Отклонён

# Secure-поды (должны пройти)
kubectl apply -f secure-manifests/01-secure.yaml            # Принят
```

## Что проверяется

| Правило | ConstraintTemplate | Что блокирует |
|---|---|---|
| Запрет привилегированных контейнеров | `K8sPSPPrivilegedContainer` | `securityContext.privileged: true` |
| Запрет hostPath | `K8sPSPHostPathVolume` | `volumes[].hostPath` |
| Требование runAsNonRoot + readOnlyRootFilesystem | `K8sPSPRunAsNonRoot` | Отсутствие `runAsNonRoot: true`, отсутствие `readOnlyRootFilesystem: true`, `runAsUser: 0` |
