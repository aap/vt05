#include <stdio.h>

int lastjump;

char *group0[] = { "SCFF", "SVID", "B2Y", "CBFF", "ZCAV", "LPB", "EPR", "HPR_ZY" };
char *groupe[] = { "ZXZY", "X8", "IXDY", "IX", "ZA", "M1", "ZX", "M0" };
char *groupf[] = { "DXDY", "IA", "IA1", "IY", "DY", "IROM", "DX", "DA" };
char *groupg[] = { "M2A", "A2M", "M2U", "B2M", "M2X", "U2M", "M2B", "___" };
char *grouph0[] = { "PSCJ", "TABJ", "KCLJ", "FRQJ", "PRQJ", "TRUJ", "UTJ", "TOSJ" };
char *grouph1[] = { "URJ", "AEMJ", "ALMJ", "ADXJ", "AEM2J", "TRUJ", "VSCJ", "KEYJ" };

char*
disas(int addr, int inst)
{
	static char buf[1024];
	char *p = buf;
	p += sprintf(p, "%04o %03o %02X\t", addr, inst, inst);

	if(lastjump){
		p += sprintf(p, ".AD %o", inst);
		lastjump = 0;
	}else if(inst & 0200){
		p += sprintf(p, ".LD %o", inst&0177);
	}else {
		int bcd = (inst>>4)&7;
		if((inst&017)==0)
			p += sprintf(p, "%s", group0[bcd]);
		else{
			int x = 0;
			if(inst&010){
				p += sprintf(p, "%s", groupe[bcd]);
				x = 1;
			}
			if(inst&4){
				if(x) p += sprintf(p, "|");
				p += sprintf(p, "%s", groupf[bcd]);
				x = 1;
			}
			if(inst&2){
				if(x) p += sprintf(p, "|");
				p += sprintf(p, "%s", groupg[bcd]);
				x = 1;
			}
			if(inst&1){
				if(x) p += sprintf(p, "|");
				p += sprintf(p, "%s or %s", grouph0[bcd], grouph1[bcd]);
				lastjump = 1;
			}
		}
	}

	return buf;
}

int
main()
{
	int i;
	FILE *bin = fopen("vt52rom.bin", "rb");
	for(i = 0; i < 1024; i++)
		printf("%s\n", disas(i, getc(bin)));
	return 0;
}
