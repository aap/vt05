#include <stdio.h>

int
main()
{
	int i;
	FILE *bin = fopen("vt52rom.bin", "rb");
	for(i = 0; i < 1024; i++)
		printf("%02X\n", getc(bin));
	return 0;
}
