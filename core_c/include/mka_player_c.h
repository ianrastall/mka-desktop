#ifndef MKA_PLAYER_C_H
#define MKA_PLAYER_C_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#ifdef MP_BUILD_DLL
#define MP_API __declspec(dllexport)
#else
#define MP_API __declspec(dllimport)
#endif
#define MP_CALL __cdecl

typedef struct MpCore MpCore;
typedef struct MpResult MpResult;

enum MpStatus {
    MP_OK, MP_INVALID_ARGUMENT, MP_MALFORMED_REQUEST, MP_PANIC,
    MP_UNUSABLE, MP_CREATE_FAILED, MP_TIMEOUT, MP_SHUT_DOWN
};

/* Compatibility ABI for the original MKA Player. The payload schema is
   proto/mka_player.proto. Results own their bytes until mp_result_free(). */
MP_API uint32_t MP_CALL mp_abi_version(void);
MP_API int32_t MP_CALL mp_create(const uint8_t*, size_t, MpCore**, MpResult**);
MP_API int32_t MP_CALL mp_call(const MpCore*, const uint8_t*, size_t, MpResult**);
MP_API int32_t MP_CALL mp_wait_events(const MpCore*, uint32_t, MpResult**);
MP_API int32_t MP_CALL mp_shutdown(const MpCore*, int32_t);
MP_API int32_t MP_CALL mp_result_bytes(const MpResult*, const uint8_t**, size_t*);
MP_API void MP_CALL mp_result_free(MpResult*);
MP_API void MP_CALL mp_destroy(MpCore*);

#ifdef __cplusplus
}
#endif
#endif
