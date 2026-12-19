<p align="center">
  <img alt="OSIE" src=".github/assets/osie-logo-light.svg#gh-light-mode-only" width="180">
  <img alt="OSIE" src=".github/assets/osie-logo-dark.svg#gh-dark-mode-only" width="180">
</p>

<h1 align="center">OSIE Helm chart</h1>

<p align="center">
  <strong>The OpenStack dashboard and billing system, on Kubernetes</strong><br>
  The <code>osie/osie</code> chart, published at helm.osie.io
</p>

<p align="center">
  <a href="https://github.com/osie-io/osie-helm/actions/workflows/release.yml"><img alt="Release" src="https://github.com/osie-io/osie-helm/actions/workflows/release.yml/badge.svg"></a>
  <a href="https://helm.osie.io/index.yaml"><img alt="Chart version" src="https://img.shields.io/badge/dynamic/yaml?url=https%3A%2F%2Fhelm.osie.io%2Findex.yaml&query=%24.entries.osie%5B0%5D.version&label=chart&color=4F52C9"></a>
  <a href="LICENSE"><img alt="License: GPL-3.0" src="https://img.shields.io/badge/license-GPL--3.0-4F52C9"></a>
</p>

<p align="center">
  <a href="#install"><strong>Install</strong></a>
  &nbsp;·&nbsp;
  <a href="#configuration">Configuration</a>
  &nbsp;·&nbsp;
  <a href="#exposing-osie-with-the-gateway-api">Gateway API</a>
  &nbsp;·&nbsp;
  <a href="#mongodb-and-rabbitmq-over-tls">TLS to MongoDB and RabbitMQ</a>
  &nbsp;·&nbsp;
  <a href="#upgrading-from-the-bundled-mongodb-rabbitmq-or-keycloak">Upgrading from bundled services</a>
</p>

<br>

> [!IMPORTANT]
> Running the MongoDB, RabbitMQ or Keycloak bundled with chart 26.8.2 or earlier? Read
> [Upgrading from the bundled MongoDB, RabbitMQ or Keycloak](#upgrading-from-the-bundled-mongodb-rabbitmq-or-keycloak)
> before you upgrade.

## About

[OSIE](https://osie.io) is the dashboard and billing system for OpenStack clouds. This chart deploys
its three components:

| Component | Runs as | What it is |
|---|---|---|
| `osie-api` | StatefulSet | the API, the scheduled jobs and billing |
| `osie-ui` | Deployment | the client portal, at `/` |
| `osie-admin` | Deployment | the admin console, at `/osie_admin/` or on [its own hostname](#the-admin-console-on-its-own-hostname) |

The chart deploys only OSIE. MongoDB, RabbitMQ and, when you use one, the identity provider run
outside it. [osie/deployment](https://github.com/osie/deployment/tree/main/kubernetes) has manifests
for the Percona MongoDB and RabbitMQ operators.

## Requirements

- Kubernetes and Helm 3 or 4
- a MongoDB replica set and a RabbitMQ that the cluster can reach
- an ingress controller, or a Gateway API controller, and a DNS name pointing at it
- an OSIE license key
- optionally an OpenID Connect identity provider; without one, users sign in with OSIE's own accounts

## Install

Add the repository:

```bash
helm repo add osie https://helm.osie.io
helm repo update
```

Write a `values.yaml`. This one assumes [ingress-nginx](https://kubernetes.github.io/ingress-nginx/deploy/#quick-start),
[cert-manager](https://cert-manager.io/docs/installation/) with a ClusterIssuer called `letsencrypt`,
and MongoDB and RabbitMQ from the operator manifests in osie/deployment:

```yaml
license:
  key: "<your license key>"

global:
  ingress:
    enabled: true
    hostname: "osie.mycompany.com"
    ingressClassName: "nginx"
    annotations:
      cert-manager.io/cluster-issuer: letsencrypt
    tls: true
  # Leave out to sign in with OSIE's own accounts
  oauth2:
    issuerUri: "https://login.mycompany.com/realms/osie"

externalMongodb:
  hosts: "mongodb-rs0"
  database: osie
  existingSecret: mongodb-users
  existingSecretUsernameKey: MONGODB_DATABASE_ADMIN_USER
  existingSecretPasswordKey: MONGODB_DATABASE_ADMIN_PASSWORD

externalRabbitmq:
  host: rabbitmq
  existingSecret: rabbitmq-default-user
  existingSecretUsernameKey: username
  existingSecretPasswordKey: password
```

Install it:

```bash
helm install osie osie/osie -n osie --create-namespace -f values.yaml
```

Once it is up, the pods look like this:

```
osie-admin-6859d96764-2rxtk   1/1     Running   0          18m
osie-admin-6859d96764-tn5lw   1/1     Running   0          18m
osie-api-0                    1/1     Running   0          18m
osie-api-1                    1/1     Running   0          15m
osie-ui-5b85f6586c-4dk2p      1/1     Running   0          18m
osie-ui-5b85f6586c-tm8gq      1/1     Running   0          18m
```

The [installation guide](https://osie.io/docs/operators-manual/kubernetes-install/) covers the full
install.

## Configuration

The settings most installs touch. [values.yaml](charts/osie/values.yaml) documents every option.

| Value | Purpose |
|---|---|
| `license.key` | the OSIE license key |
| `global.ingress` | hostname, ingress class, annotations and TLS for one Ingress per component |
| `global.gateway` | HTTPRoutes for the Gateway API instead, see [below](#exposing-osie-with-the-gateway-api) |
| `global.baseUrl` | the public URL when OSIE is exposed some other way |
| `global.oauth2` | `issuerUri`, `clientId`, `audience` and `logoutUrl` of an OpenID Connect identity provider |
| `adminApi.oauth2` | the issuers and clients trusted on the admin API (`/admin_api/v1`) |
| `externalMongodb` | `hosts` (required), database, credentials from a Secret, TLS |
| `externalRabbitmq` | `host` (required), vhost, credentials from a Secret, TLS |
| `encryption.bcrypt` | the password secret, or an existing Secret holding it |
| `smtp` | the mail server for the email OSIE sends |
| `api`, `ui`, `admin` | per component: replicas, image, resources, autoscaling, scheduling, Ingress and Gateway overrides, extra volumes and environment |

## Browsers without internet access

The client portal's and the admin console's images load their pages' scripts and styles from a global CDN,
so the browsers that open them need outbound HTTPS to the internet. Where they cannot, run the images that
serve these files themselves: the release's version, the chart's `appVersion`, with `-nocdn`. The chart then no
longer sets the version of these two images, so set the new one at every upgrade:

```yaml
ui:
  image:
    tag: "<version>-nocdn"
admin:
  image:
    tag: "<version>-nocdn"
```

## Exposing OSIE with the Gateway API

Instead of `global.ingress`, OSIE can be exposed with the [Gateway API](https://gateway-api.sigs.k8s.io/)
on clusters running a Gateway controller such as [kgateway](https://kgateway.dev), Envoy Gateway or
Istio. The chart creates one `HTTPRoute` per component. The `GatewayClass`, the `Gateway` and its TLS
certificates are yours to manage.

You need:
- the Gateway API CRDs and a Gateway controller
- a `Gateway` whose listener allows routes from the release namespace
- your DNS name pointing at the Gateway address

```yaml
global:
  gateway:
    enabled: true
    hostname: "osie.mycompany.com"
    parentRefs:
      - name: osie-gateway
        namespace: gateway-system
        sectionName: https
    # Set when the Gateway listener terminates TLS, so OSIE advertises its URLs as https
    tls: true
```

Per component, `api.gateway`, `ui.gateway` and `admin.gateway` accept `hostname`, `paths`,
`pathType`, `filters` and `timeouts`, plus a `parentRefs` override to attach a component to a
different Gateway.

TLS works differently than with an Ingress. cert-manager issues certificates for the `Gateway`, not
for routes, so `global.gateway.annotations` land on the `HTTPRoute`s, where a
`cert-manager.io/cluster-issuer` does nothing. Annotate your `Gateway` instead, give its listener a
`tls.certificateRefs` secret, and run cert-manager with `config.enableGatewayAPI=true`. If you solve
ACME HTTP-01 challenges, use a `gatewayHTTPRoute` solver in the issuer. `global.gateway.tls` only
decides whether OSIE advertises its URLs as https.

## The admin console on its own hostname

By default the admin console answers at `/osie_admin/` on the client portal's hostname, so an
upgrade changes no URL. The recommended setup gives it a hostname of its own and serves it at the
root:

```yaml
admin:
  contextPrefix: ""
  ingress:
    hostname: "admin.osie.mycompany.com"   # with the Gateway API: admin.gateway.hostname
```

- Choose a hostname under the portal's domain, such as `admin.osie.mycompany.com` beside
  `osie.mycompany.com`. The console calls the API on the portal's hostname, and the sign-in session
  holds only between hostnames of the same site.
- Point the new DNS name at the same Ingress controller or Gateway. With `global.ingress.tls`, the
  chart requests its certificate as it does for the others.
- With OSIE's own sign-in, nothing else changes. With an external identity provider, register
  `https://admin.osie.mycompany.com/` as a redirect URI and a post-logout redirect URI of the admin
  client.
- After the move, old links to `/osie_admin/` on the portal's hostname open the client portal.

`admin.contextPrefix` also takes another path, such as `console`. The chart refuses an empty prefix
without a hostname of its own, because the console would take `/` from the client portal.

## MongoDB and RabbitMQ over TLS

Set `tls.enabled` on `externalMongodb` and `externalRabbitmq`. When the servers present a certificate
from a private CA, point `caConfigMap` (or `caSecret`) and `caKey` at a PEM bundle holding that CA.
The chart mounts it into the API and its `wait-for-db` init container. The API trusts it only for
those connections, so public endpoints keep the default trust store.

```yaml
externalMongodb:
  hosts: "mongodb-0.db.mycompany.com"
  port: 27017
  database: osie
  extraQueryParams: "authSource=admin&replicaSet=rs0"
  existingSecret: osie-mongodb-user
  existingSecretUsernameKey: username
  existingSecretPasswordKey: password
  tls:
    enabled: true
    caConfigMap: mycompany-trust-bundle
    caKey: ca-certificates.crt

externalRabbitmq:
  host: rabbitmq.mycompany.com
  port: 5671
  vhost: osie
  existingSecret: osie-rabbitmq-user
  existingSecretUsernameKey: username
  existingSecretPasswordKey: password
  tls:
    enabled: true
    caConfigMap: mycompany-trust-bundle
    caKey: ca-certificates.crt
```

`tls.enabled` alone, with no CA, trusts the JVM's default CAs. Only the AMQP port has to be reachable;
the RabbitMQ management port is never used.

## Upgrading

```bash
helm repo update
helm upgrade osie osie/osie -n osie -f values.yaml --timeout 2h
```

Before Helm changes the release, it runs the Job `osie-api-upgrade`: the new API image builds the
database indexes and runs the data migrations of the new release, then exits. The running API keeps
serving meanwhile. Only once the Job has succeeded does Helm replace the API: the Job `osie-api-replace`
stops every API pod, and Helm then starts the new ones, so no pod of the old version runs beside one of
the new. The API is unavailable for about a minute, from the old pods stopping until the first new pod is
ready; plan the upgrade for a quiet time. When the upgrade Job fails, Helm stops there, the release keeps
running as it was, and the Job's log names the step that failed:

```bash
kubectl -n osie logs job/osie-api-upgrade
```

Fix the cause and run the same `helm upgrade` again: the Job resumes where it stopped.

Helm waits for the Job no longer than `--timeout`, 5 minutes by default, and on a large database the
upgrade takes longer. Give it more than the upgrade needs: Helm returns as soon as the Job is done. To
know the window before you start, print the upgrade's plan, which reads the database and changes nothing:

```bash
kubectl -n osie delete job,configmap -l app.kubernetes.io/instance=osie,app.kubernetes.io/component=osie-api-upgrade
helm template osie osie/osie -n osie -f values.yaml --set api.upgrade.action=plan \
  --show-only templates/osie-api/api-upgrade-configmap.yaml \
  --show-only templates/osie-api/api-upgrade-job.yaml | kubectl -n osie create -f -
kubectl -n osie wait --for=condition=complete job/osie-api-upgrade --timeout=15m
kubectl -n osie logs job/osie-api-upgrade
```

If Helm stops waiting before the Job is done, the Job carries on. Wait for it to complete, then run the
same `helm upgrade` again: it finds nothing left to do and replaces the API.

Some steps of a release run when the new API starts, after the upgrade Job: the first API pod (`osie-api-0`)
runs them, and every API pod is ready once they are done. While an upgrade runs, never force-delete an API
pod (`--force --grace-period=0`) and never remove the node it runs on from the cluster: Kubernetes then
starts its replacement before the old one has stopped writing.

An upgrade that keeps the API image, changing only values, rolls the API pods one by one with no downtime.

The Job reads the release's own ConfigMap and secrets, so a first install runs it too. `helm uninstall`
leaves the last Job, its ConfigMap and the `osie-bcrypt` secret that holds the encryption key.

The admin console's image is `ghcr.io/osie/osie-admin-ui`. If your values set `admin.image.repository`
to `ghcr.io/osie/osie-admin`, remove that line before you upgrade: that image is no longer published.

### Mirrored images

Besides OSIE's images, an upgrade pulls `registry.k8s.io/kubectl` (`api.upgrade.replaceImage`), the image of
the Job that stops the old API pods. Where the cluster pulls its images from a mirror of its own, copy that
image to it with the same tag and point the chart at the copy:

```bash
crane copy registry.k8s.io/kubectl:v1.36.8 registry.mycompany.com/kubectl:v1.36.8
```

```yaml
api:
  upgrade:
    replaceImage:
      repository: registry.mycompany.com/kubectl
      tag: v1.36.8
imagePullSecrets:
  - name: mycompany-registry
```

The Job runs the image's own entrypoint, `kubectl`, with the chart's `imagePullSecrets`, as user 65532 on a
read-only root filesystem. Without an image it can pull, the upgrade stops after the upgrade Job and the old API
keeps serving; once the image can be pulled, run the same `helm upgrade` again.

## Upgrading from the bundled MongoDB, RabbitMQ or Keycloak

Chart versions up to 26.8.2 bundled MongoDB, RabbitMQ and Keycloak, and turned them on by default.
26.8.3 and later no longer do. They refuse to upgrade a release that still runs them, before anything
changes, because Helm would delete them with their data.

Move the release first with
[migrate-bundled](https://github.com/osie/deployment/tree/main/kubernetes/migrate-bundled), on chart
26.8.2. It moves the data onto operator-managed services in one maintenance window and writes the
settings into your values file. Then upgrade with that values file.

The check reads the cluster, which tools that only render the chart cannot do (Argo CD,
`helm template`). There the chart still requires `externalMongodb.hosts` and `externalRabbitmq.host`,
which a release on the bundled services does not have, but it cannot see a bundled Keycloak. With
Argo CD, migrate before you move the release to this chart version.

## Documentation

- [Installing OSIE on Kubernetes](https://osie.io/docs/operators-manual/kubernetes-install/)
- [values.yaml](charts/osie/values.yaml), every option with its default
- [osie/deployment](https://github.com/osie/deployment), operator manifests for MongoDB and RabbitMQ, and the Docker Compose install

## License

[GPL-3.0](LICENSE)
