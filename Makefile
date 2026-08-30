all: vt05 vt52 vt50 dp3300 gecon dm2500
WARN=-Wall -Wno-unused-parameter -Wno-parentheses -Wno-unused-result
DEPS=`sdl2-config --libs --cflags` -lm -lpthread
# AI copilot feature: begin
vt05: vt05.c terminal.c remote.c vt05chars.h args.h
	cc $(WARN) -O3 -o vt05 vt05.c terminal.c remote.c $(DEPS)
vt52: vt52.c terminal.c remote.c vt52rom.h args.h
	cc $(WARN) -O3 -o vt52 vt52.c terminal.c remote.c $(DEPS)
vt50: vt50.c terminal.c remote.c vt52rom.h args.h
	cc $(WARN) -O3 -o vt50 vt50.c terminal.c remote.c $(DEPS)
dp3300: dp3300.c terminal.c remote.c dpchars.h args.h
	cc $(WARN) -O3 -o dp3300 dp3300.c terminal.c remote.c $(DEPS)
gecon: gecon.c terminal.c remote.c dpchars.h args.h
	cc $(WARN) -O3 -o $@ gecon.c terminal.c remote.c $(DEPS)
dm2500: dm2500.c terminal.c remote.c dmchars.h args.h
	cc $(WARN) -O3 -o dm2500 dm2500.c terminal.c remote.c $(DEPS)
# AI copilot feature: end
