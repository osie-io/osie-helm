# osie-notifier

Listens on the OpenStack RabbitMQ for service notifications (nova, neutron, cinder, ...) and
forwards them to osie-api (`osie.dsn`).

## RabbitMQ TLS

For a broker that takes TLS (Kolla's `rabbitmq_enable_tls`, or any amqps-only broker):

```yaml
rabbitmq:
  addresses: "rabbitmq.example.org:5671"   # the TLS port, or amqps://rabbitmq.example.org:5671
  tls:
    enabled: true
    caSecret:
      name: openstack-rabbitmq-ca          # a secret holding the PEM CA that signed the broker's certificate
      key: ca.crt
    verifyHostname: true                   # the certificate must name the host in addresses
```

```bash
kubectl create secret generic openstack-rabbitmq-ca --from-file=ca.crt=/etc/kolla/certificates/ca/root.crt
```

Without `caSecret.name`, the broker's certificate is checked against the image's default trust
store. With a CA that did not sign the broker's certificate, the notifier refuses to connect and
logs `PKIX path building failed`.

## Queue type and length cap

```yaml
notifications:
  queue: osie-notifier
  queueType: classic   # or quorum, for brokers switched to quorum queues (Kolla 2024.1 and later)
  maxLength: 100000    # past it the oldest events are dropped, so a stopped notifier cannot fill the broker
```

The queue is durable in both types: RabbitMQ 4.3 and later refuse the transient queue that
notifiers before 26.12 declared.

## Upgrading from a notifier before 26.12

Nothing to do. On its first start the notifier finds the old transient queue, deletes it and
declares the new one, logging `Queue 'osie-notifier' exists with other settings`. Events still in
the old queue are dropped; OSIE's periodic sync covers them. The same happens when `queueType` or
`maxLength` changes.

The deployment uses `updateStrategy.type: Recreate`: the old notifier stops before the new one
starts, so an old and a new pod never declare the queue differently at the same time. Events wait
in the queue while it restarts.

The health probes now use the management port, 8081.
