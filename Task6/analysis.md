# Отчёт по результатам анализа Kubernetes Audit Log

## Среда и методика

- Кластер: Minikube v1.35.1, Kubernetes v1.35.1
- Audit logging: `audit-log-path=-` (stdout apiserver), политика в `/etc/ssl/certs/audit-policy.yaml`
- Экспорт лога: `kubectl logs kube-apiserver-minikube -n kube-system | grep '"kind":"Event"' > audit.log`
- Фильтрация: `sh filter-audit.sh audit.log` → `audit-extract.json`

## Подозрительные события

1. Доступ к секретам:
   - Кто: `minikube-user` с impersonation `--as=system:serviceaccount:secure-ops:monitoring`.
   - Где: namespace `kube-system`, секрет `bootstrap-token-kvkjx3`.
   - Почему подозрительно: сервисный аккаунт из пользовательского namespace `secure-ops` пытается получить доступ к секретам в системном namespace `kube-system`. Запрос отклонён (HTTP 403 Forbidden), но сам факт попытки — типичный паттерн разведки (reconnaissance). В случае ослабленной RBAC-политики злоумышленник мог бы извлечь bootstrap-токен и использовать его для присоединения нод к кластеру.

2. Привилегированные поды:
   - Кто: `minikube-user` (администратор кластера).
   - Комментарий: создан под `privileged-pod` в namespace `secure-ops` с `securityContext.privileged: true` (HTTP 201 Created — успешно). Привилегированный контейнер имеет полный доступ к хост-системе (устройства, файловые системы, сетевой стек), что позволяет выполнить container escape и скомпрометировать узел. В продакшн-среде это должно блокироваться через PodSecurity Admission или OPA Gatekeeper.

3. Использование kubectl exec в чужом поде:
   - Кто: `minikube-user`.
   - Что делал: `kubectl exec` в поде CoreDNS (`coredns-7d764666f9-8wpjz`) в namespace `kube-system` (HTTP 101 Switching Protocols — успешно). Запустил `cat /etc/resolv.conf`. CoreDNS — критический системный компонент; выполнение произвольных команд в нём позволяет извлечь конфигурацию DNS, внедрить вредоносные записи или использовать под как плацдарм для lateral movement.

4. Создание RoleBinding с правами cluster-admin:
   - Кто: `minikube-user`.
   - К чему привело: создан `RoleBinding` `escalate-binding` в namespace `secure-ops`, привязывающий SA `monitoring` к `ClusterRole` `cluster-admin` (HTTP 201 Created — успешно). Это классическая эскалация привилегий: после этого любой под, работающий под SA `monitoring`, получает полные права на весь кластер — удаление ресурсов, чтение всех секретов, модификация RBAC.

5. Удаление audit-policy.yaml:
   - Кто: `minikube-user` с impersonation `--as=admin`.
   - Возможные последствия: попытка удалить конфигурацию аудита через `kubectl delete -f audit-policy.yaml --as=admin`. Kubernetes API вернул только discovery-запросы (GET /api, /apis — код 304), т.к. `Policy` из `audit.k8s.io/v1` не является управляемым API-ресурсом. Однако сам факт попытки — тактика anti-forensics (заметание следов). При успехе все последующие действия перестали бы логироваться.

## Ошибки политики RBAC

1. **Отсутствие ограничений на создание привилегированных подов.** Нет PodSecurity Admission или OPA Gatekeeper — под с `privileged: true` создан успешно.
2. **Нет ограничений на создание RoleBinding с ClusterRole cluster-admin.** Любой пользователь с правами на создание RoleBinding может назначить любому SA максимальные привилегии.
3. **Отсутствие ограничений на `kubectl exec` в системных namespace.** Пользователи могут выполнять команды в подах `kube-system`, создавая вектор атаки на системные компоненты.
4. **Возможность impersonation (`--as=admin`).** Отсутствие ограничений на API impersonation позволяет действовать от имени других учётных записей.
5. **SA `monitoring` создан без явных ограничений.** Не применены Role/RoleBinding с минимальными привилегиями (принцип least privilege), что позволило использовать SA для эскалации.

## Вывод

Анализ audit.log выявил пять критических инцидентов безопасности, демонстрирующих полную цепочку атаки: разведка (доступ к секретам kube-system, код 403) → закрепление (создание привилегированного пода) → lateral movement (exec в CoreDNS) → эскалация привилегий (RoleBinding → cluster-admin) → заметание следов (попытка удаления audit-policy).

Компрометацией кластера можно считать:
- Успешное создание привилегированного пода (container escape).
- Успешное создание RoleBinding с cluster-admin (полный контроль над кластером).

Рекомендации:
- Внедрить PodSecurity Admission (restricted) или OPA Gatekeeper для блокировки привилегированных подов.
- Ограничить создание RoleBinding/ClusterRoleBinding через admission webhooks.
- Запретить `kubectl exec` в namespace `kube-system` через RBAC.
- Ограничить API impersonation — разрешить только конкретным сервисным аккаунтам.
- Настроить алерты на подозрительные паттерны в audit.log.
