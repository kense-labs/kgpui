K ?= k
JAVA ?= java
TLA2TOOLS_JAR ?= tla2tools.jar
TESTS = assets clip document editor events executor grid inspect interaction kgpui list path position query recycle semantics shutdown svg text touch unicode visual
MODELS = $(basename $(notdir $(wildcard verification/*.tla)))

.PHONY: test check desktop formal bench
test: check
	@mkdir -p target
	@set -e; for test in $(TESTS); do echo "$$test"; $(K) --debug tests/$$test.k; done
	$(K) build --debug tests/worker.k -o target/worker
	target/worker
	$(K) --debug tests/bidi.k < tests/bidi_cases.txt
	gzip -dc tests/line_cases.gz > target/line.txt
	$(K) --debug tests/line.k < target/line.txt
	gzip -dc tests/reorder_cases.txt.gz > target/reorder.txt
	$(K) build tests/reorder.k -o target/reorder
	target/reorder < target/reorder.txt
	gzip -dc tests/png_cases.gz > target/png.txt
	gzip -dc tests/png_expected.gz > target/expected.txt
	$(K) --debug tests/png.k < target/png.txt > target/actual.txt
	cmp target/expected.txt target/actual.txt

check:
	$(K) format --check .
	@! grep -En '^extern |^import .* from ' *.k

desktop:
	$(K) --debug tests/refresh.k
	$(K) --debug examples/counter.k -- --smoke

bench:
	@mkdir -p target
	$(K) build tests/bench.k -o target/bench
	target/bench

formal:
	@mkdir -p target
	@set -e; for model in $(MODELS); do \
	  echo "$$model"; \
	  $(JAVA) -XX:+UseParallelGC -Xmx512m -cp "$(TLA2TOOLS_JAR)" tlc2.TLC \
	    -workers 1 -metadir "target/$$model-states" -config "verification/$$model.cfg" "verification/$$model.tla" > "target/$$model.log" 2>&1 || { cat "target/$$model.log"; exit 1; }; \
	  grep -E "^[0-9]+ states generated, [0-9]+ distinct states found" "target/$$model.log"; \
	done
