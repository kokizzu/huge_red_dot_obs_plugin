SCRIPT := huge_red_dot.lua
OBS_SCRIPTS_DIR ?= $(HOME)/.config/obs-studio/scripts
APT_DEPS := obs-studio luajit libx11-6 libxrandr2 libxfixes3 libcairo2

.PHONY: check install install-deps uninstall print-install-path

check:
	luajit -b $(SCRIPT) /tmp/huge_red_dot.ljbc
	luajit tests/load-script.lua
	DISPLAY= luajit tests/backend-load.lua

install-deps:
	sudo apt-get update
	sudo apt-get install -y $(APT_DEPS)

install: check
	install -d "$(OBS_SCRIPTS_DIR)"
	install -m 0644 "$(SCRIPT)" "$(OBS_SCRIPTS_DIR)/$(SCRIPT)"

uninstall:
	rm -f "$(OBS_SCRIPTS_DIR)/$(SCRIPT)"

print-install-path:
	@printf '%s/%s\n' "$(OBS_SCRIPTS_DIR)" "$(SCRIPT)"
