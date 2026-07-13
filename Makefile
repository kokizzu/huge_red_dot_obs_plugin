SCRIPT := huge-red-dot-rec.lua
OBS_SCRIPTS_DIR ?= $(HOME)/.config/obs-studio/scripts

.PHONY: check install uninstall print-install-path

check:
	luajit -b $(SCRIPT) /tmp/huge-red-dot-rec.ljbc
	luajit tests/load-script.lua
	DISPLAY= luajit tests/backend-load.lua

install: check
	install -d "$(OBS_SCRIPTS_DIR)"
	install -m 0644 "$(SCRIPT)" "$(OBS_SCRIPTS_DIR)/$(SCRIPT)"

uninstall:
	rm -f "$(OBS_SCRIPTS_DIR)/$(SCRIPT)"

print-install-path:
	@printf '%s/%s\n' "$(OBS_SCRIPTS_DIR)" "$(SCRIPT)"
