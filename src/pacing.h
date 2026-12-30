// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <stdint.h>

// The renderer accepts a sample before the display scans it out. These are
// submission intervals, never a count of physical display refreshes.
typedef struct {
    uint64_t sent, previous, longest, gaps, intervals, bins[252];
} GPPacing;

static inline void gpSubmitted(GPPacing *p, uint64_t ns) {
    if(p->previous && ns > p->previous) {
        uint64_t d=ns-p->previous;
        if(d > p->longest)p->longest=d;
        p->gaps+=d>33333334;
        p->intervals++;
        uint64_t ms=d/1000000 + (d%1000000 != 0);
        p->bins[ms>250 ? 251 : ms]++;
    }
    p->previous=ns;
    p->sent++;
}

// Upper edge in ms, 251 means >250 ms. No interval crosses a recording boundary.
static inline unsigned gpPercentile(const GPPacing *p,unsigned percent) {
    if(!p->intervals)return 0;
    uint64_t target=(p->intervals*percent+99)/100, sum=0;
    for(unsigned i=1;i<=251;i++)if((sum+=p->bins[i])>=target)return i;
    return 251;
}
