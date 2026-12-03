#include <stdio.h>
#include "pan_model.h"
int main(void) {
	/* GPU_ID as our kernel reports it: 0x9080 << 16 (r0p1 -> 0x0010) */
	const struct pan_model *m = pan_get_model((uint64_t)0x90800010, 0);
	const struct pan_model *g57 = pan_get_model((uint64_t)0x90910000, 0);
	printf("0x90800010 -> %s (prod 0x%x, tb %u/%u, fma %u)\n", m ? m->name : "NULL",
	       m ? m->gpu_prod_id : 0, m ? m->tilebuffer.color_size : 0, m ? m->tilebuffer.z_size : 0, m ? m->rates.fma : 0);
	printf("0x90910000 -> %s\n", g57 ? g57->name : "NULL");
	return m ? 0 : 1;
}
