/*
 * Minimal AOSP FMRadio config hook for the MT6631 FM receiver.
 *
 * packages/apps/FMRadio/jni/fmr/fmr_core.cpp loads libfmcust.so and calls
 * CUST_get_cfg() to fill in struct CUST_cfg_ds. The layout below mirrors
 * that header; no MediaTek proprietary code is used.
 */

#include <stdint.h>

struct fm_fake_channel {
    int freq;
    int rssi_th;
    int reserve;
};

struct fm_fake_channel_t {
    int size;
    struct fm_fake_channel *chan;
};

struct CUST_cfg_ds {
    int16_t chip;
    int32_t band;
    int32_t low_band;
    int32_t high_band;
    int32_t seek_space;
    int32_t max_scan_num;
    int32_t seek_lev;
    int32_t scan_sort;
    int32_t short_ana_sup;
    int32_t rssi_th_l2;
    struct fm_fake_channel_t *fake_chan;
};

/* FMR_SevereDensense() dereferences this unconditionally, so keep it valid. */
static struct fm_fake_channel fake_channels[] = {
    { 0, 0, 0 },
};

static struct fm_fake_channel_t fake_channel_info = {
    0,
    fake_channels,
};

extern "C" int CUST_get_cfg(struct CUST_cfg_ds *cfg)
{
    if (cfg == nullptr) {
        return -1;
    }

    cfg->chip = 0x6631;          /* FM_CHIP_MT6631 */
    cfg->band = 1;               /* FM_BAND_UE */
    cfg->low_band = 875;         /* 87.5 MHz, in 100 kHz units */
    cfg->high_band = 1080;       /* 108.0 MHz, in 100 kHz units */
    cfg->seek_space = 1;         /* 100 kHz */
    cfg->max_scan_num = 40;      /* FMR_SCAN_CH_SIZE */
    cfg->seek_lev = 4;           /* FM_SEEKTH_LEVEL_DEFAULT */
    cfg->scan_sort = 0;          /* FM_SCAN_SORT_NON */
    cfg->short_ana_sup = 1;      /* fm_true */
    cfg->rssi_th_l2 = -102;      /* FM_CHIP_DESE_RSSI_TH */
    cfg->fake_chan = &fake_channel_info;

    return 0;
}
