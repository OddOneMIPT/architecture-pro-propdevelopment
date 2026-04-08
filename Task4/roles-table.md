Для корректной валидации scripts необходим запушенный кластер minikube

namespace `propdevelopment`


# Таблица ролей Kubernetes для PropDevelopment

| Роль | Права роли | Группы пользователей |
| --- | --- | --- |
| `cluster-admin` | Полный доступ ко всем ресурсам кластера во всех namespace. Включает управление RBAC, секретами, PV, узлами кластера. Встроенная ClusterRole Kubernetes. | Администраторы платформы (DevOps-лид, руководитель IT-инфраструктуры). Минимальное число пользователей (1-2 человека). |
| `namespace-admin` | Полный доступ к ресурсам в пределах назначенного namespace: создание/удаление/изменение Deployments, Services, ConfigMaps, Secrets, Pods, Jobs, CronJobs, Ingress, NetworkPolicies, ServiceAccounts, Roles, RoleBindings. | DevOps-инженеры продуктовых команд. Каждая команда имеет доступ только к namespace своего домена (sales, tenant, finance, data). |
| `developer` | Управление рабочими нагрузками в назначенном namespace: создание/изменение/удаление Deployments, Pods, Services, ConfigMaps, Jobs. Просмотр логов подов (`pods/log`). Выполнение команд в подах (`pods/exec`). Запрещён доступ к Secrets, Roles, RoleBindings, NetworkPolicies. | Разработчики продуктовых команд. Доступ ограничен namespace их домена. |
| `viewer` | Только просмотр (get, list, watch) всех ресурсов в назначенном namespace: Pods, Deployments, Services, ConfigMaps, Ingress, Events. Запрещён просмотр Secrets. Запрещены любые изменения. | Бизнес-аналитики, владельцы продуктов, менеджеры операционных команд. Используется для мониторинга состояния сервисов. |
| `security-auditor` | Просмотр (get, list, watch) всех ресурсов во всех namespace, включая Secrets, Roles, RoleBindings, ClusterRoles, ClusterRoleBindings, NetworkPolicies, PodSecurityPolicies. Запрещены любые изменения. | Специалист по ИБ. ClusterRole, чтобы обеспечить полный обзор безопасности кластера. |
