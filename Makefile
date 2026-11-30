.PHONY: up check traffic mtls down

up:
	./scripts/up.sh

check:
	./scripts/check.sh

traffic:
	./scripts/traffic.sh

mtls:
	./scripts/mtls-check.sh

down:
	./scripts/down.sh
