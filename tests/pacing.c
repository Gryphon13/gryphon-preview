// SPDX-License-Identifier: GPL-2.0-or-later
#include "../src/pacing.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    GPPacing p={0};
    uint64_t ns=1;
    gpSubmitted(&p,ns);
    assert(!gpPercentile(&p,95));
    for(int i=0;i<100;i++)
        gpSubmitted(&p,ns+=(i<95?16666667:i<99?34000000:310000000));
    assert(p.sent==101 && p.gaps==5 && p.longest==310000000);
    assert(gpPercentile(&p,95)==17 && gpPercentile(&p,99)==34 && gpPercentile(&p,100)==251);
    p.previous=0; // resume after occlusion
    gpSubmitted(&p,ns+10000000000ULL);
    assert(p.sent==102 && p.intervals==100 && p.gaps==5);
    puts("PASS: submission timing, percentiles, outliers and visibility");
}
