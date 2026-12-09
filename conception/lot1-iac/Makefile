# Point d'entrée unique prévu par le cahier des charges (lot 1). Squelette de conception, non déployé.
PROFILE ?= container   # vm | container
TF  := terraform -chdir=infra/vm/terraform
INV := ansible/inventories/$(PROFILE).ini

.PHONY: up down lint seed demo

up:
	@echo ">> Déploiement, profil $(PROFILE)"
ifeq ($(PROFILE),vm)
	$(TF) init -input=false
	$(TF) apply -auto-approve
	$(TF) output -raw inventaire_ansible > ansible/inventories/vm.ini
	ansible-playbook -i $(INV) ansible/site.yml
else
	docker compose -f infra/container/compose/docker-compose.yml up -d
	ansible-playbook -i $(INV) ansible/site.yml
endif

down:
ifeq ($(PROFILE),vm)
	$(TF) destroy -auto-approve
else
	docker compose -f infra/container/compose/docker-compose.yml down -v
endif

lint:
	terraform fmt -check -recursive infra/
	ansible-lint ansible/

seed:  ## lots 3 et 3b : scénarios d'attaque rejoués (non écrit)
	@echo "à écrire : scripts/seed.sh" && false

demo:  ## lot 6 : chaîne complète de bout en bout (non écrit)
	@echo "à écrire : scripts/demo.sh" && false
