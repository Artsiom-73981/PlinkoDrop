#pragma once
/* pariapp engine — exported C API. All payloads are opaque encrypted bytes. */

#include <stddef.h>
#include <stdint.h>

#if defined(__cplusplus)
extern "C" {
#endif

typedef struct PxTable PxTable;

PxTable *px_rise(const uint8_t *save, size_t save_len, uint64_t seed, uint64_t *key_out);
uint8_t *px_deal(PxTable *table, uint32_t code, const uint8_t *data, size_t data_len, size_t *reply_len);
void px_shed(uint8_t *reply, size_t reply_len);
void px_rest(PxTable *table);

#if defined(__cplusplus)
}
#endif
