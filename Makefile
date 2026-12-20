ODIN ?= odin
ARGS ?= help
OUT ?= reports/demo
THREADS ?= 1,4,8,12,16,24
PROJECT ?= cases/spiral.json
STUDIO_OUT ?= reports/work
STUDIO_ARGS ?=
IMAGE_FORMAT ?= jpeg
JPEG_QUALITY ?= 86
REGEN_RESUME ?= 0
IMAGE_FLAGS := -define:RF_IMAGE_FORMAT=$(IMAGE_FORMAT) -define:RF_JPEG_QUALITY=$(JPEG_QUALITY)
ifeq ($(filter $(IMAGE_FORMAT),jpeg jpg png),)
$(error IMAGE_FORMAT must be jpeg, jpg or png)
endif

RF_INPUTS := Makefile $(wildcard cmd/rf/*.odin src/*/*.odin)
# Compile-time fixtures used by #load in the package tests.
RF_INPUTS += $(wildcard cases/*.json cases/*.stl references/*.s2p)

.PHONY: all build release debug check test test-debug test-release FORCE convert-reports
.PHONY: regen_reports clean_reports list_reports
.PHONY: assess run demo studio gallery simulate verify verify-fast verify-reference check-reports bench clean help

all: build
build release: rf
debug: rf-debug

.rf-image-config: FORCE
	@printf '%s\n' '$(IMAGE_FLAGS)' | cmp -s - $@ || printf '%s\n' '$(IMAGE_FLAGS)' > $@

rf: $(RF_INPUTS) .rf-image-config
	$(ODIN) build cmd/rf $(IMAGE_FLAGS) -o:speed -microarch:native -lto:thin -vet -define:RF_BUILD="-o:speed -microarch:native -lto:thin -vet" -out:$@

rf-debug: $(RF_INPUTS) .rf-image-config
	$(ODIN) build cmd/rf $(IMAGE_FLAGS) -debug -vet -out:$@

check:
	$(ODIN) check cmd/rf $(IMAGE_FLAGS) -vet
	$(ODIN) check cmd/check_reports $(IMAGE_FLAGS) -vet
	$(ODIN) check cmd/regen_reports $(IMAGE_FLAGS) -vet
	$(ODIN) check cmd/assess -vet
	$(ODIN) check cmd/convert_reports $(IMAGE_FLAGS) -vet

test: test-debug test-release test-reports

.PHONY: test-reports
test-reports:
	$(ODIN) test cmd/regen_reports $(IMAGE_FLAGS) -vet -out:rf-reports-test

test-debug:
	$(ODIN) test cmd/rf $(IMAGE_FLAGS) -all-packages -debug -vet -sanitize:address -out:rf-test

test-release:
	$(ODIN) test cmd/rf $(IMAGE_FLAGS) -all-packages -o:speed -microarch:native -lto:thin -vet -define:GUIDE=true -define:MAX_LEVEL=2 -out:rf-test-release

run: rf
	./rf $(ARGS)

demo: rf
	./rf demo halfwave --out "$(OUT)"

studio: rf
	./rf studio "$(PROJECT)" --out "$(STUDIO_OUT)" $(STUDIO_ARGS)

gallery: rf
	./rf studio "$(PROJECT)" --out "$(STUDIO_OUT)" --solve --export $(STUDIO_ARGS)

simulate: rf
	./rf simulate "$(PROJECT)" --out "$(STUDIO_OUT)/solution"

verify: verify-fast verify-reference

verify-fast: rf
	./rf verify --suite fast

verify-reference: rf
	./rf verify --suite reference

rf-assess: $(RF_INPUTS) $(wildcard cmd/assess/*.odin)
	$(ODIN) build cmd/assess -vet -out:$@

assess: rf-assess
	./rf-assess

rf-regen: $(RF_INPUTS) $(wildcard cmd/regen_reports/*.odin) .rf-image-config
	$(ODIN) build cmd/regen_reports $(IMAGE_FLAGS) -vet -out:$@

rf-check-reports: $(RF_INPUTS) $(wildcard cmd/check_reports/*.odin) .rf-image-config
	$(ODIN) build cmd/check_reports $(IMAGE_FLAGS) -vet -out:$@

# Start one solver at a time even under make -j. Each simulation owns
# its worker budget. Require the complete inventory before reporting success.
regen_reports: rf rf-assess rf-regen rf-check-reports
	./rf-regen $(if $(filter 1,$(REGEN_RESUME)),--resume)
	./rf-check-reports --complete

list_reports: rf-regen
	@./rf-regen --list

clean_reports: rf-regen
	./rf-regen --clean

check-reports: rf-check-reports
	./rf-check-reports

convert-reports:
	$(ODIN) run cmd/convert_reports $(IMAGE_FLAGS) -o:speed -vet -out:rf-convert -- --replace

bench: rf
	./rf bench --threads "$(THREADS)"

clean:
	$(RM) rf rf-debug rf-test rf-test-release rf-check-reports rf-assess rf-convert rf-regen rf-reports-test .rf-image-config

help:
	@printf '%s\n' \
	  'make                    Build the optimized rf executable' \
	  'make IMAGE_FORMAT=png   Use lossless PNG instead of default JPEG (JPEG_QUALITY=86)' \
	  'make convert-reports    Verify and replace local report PNGs with JPEG and update links' \
	  'make debug              Build rf-debug with debug information' \
	  'make check              Type-check and vet all commands' \
	  'make test               Run diagnostic, optimized and report tests' \
	  'make test-debug         Run package tests with AddressSanitizer' \
	  'make test-release       Run optimized tests with extended guide and sphere checks' \
	  'make test-reports       Check regeneration paths, variants and diagnostic handling' \
	  'make run ARGS="version" Pass arguments to rf (defaults to help)' \
	  'make demo               Run the half-wave example (OUT=reports/demo)' \
	  'make studio             Open RF Studio (PROJECT=cases/spiral.json)' \
	  'make gallery            Solve PROJECT and export the studio views without a display' \
	  'make simulate           Solve PROJECT and save full-sphere data in STUDIO_OUT/solution' \
	  'make verify             Run verify-fast and verify-reference' \
	  'make regen_reports      Rebuild all reproducible studies and images, then audit them' \
	  'make regen_reports REGEN_RESUME=1  Reuse complete jobs from an interrupted run' \
	  'make list_reports       List every managed output for this image format' \
	  'make clean_reports      Remove managed outputs in both formats, preserving notes and user work' \
	  'make assess             Compare the stored sensitivity runs' \
	  'make check-reports      Audit existing reports and local links' \
	  'make bench              Benchmark with THREADS=1,4,8,12,16,24' \
	  'make clean              Remove only generated executables'
