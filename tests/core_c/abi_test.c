#include <mka_player_c.h>
#include <string.h>

int main(void)
{
    MpCore *player = NULL;
    const uint8_t bad[] = {0xff, 0xff, 0xff};
    if (mp_abi_version() != 1)
        return 1;
    if (mp_create(bad, sizeof bad, &player, NULL) != MP_MALFORMED_REQUEST || player)
        return 2;
    if (mp_result_bytes(NULL, NULL, NULL) != MP_INVALID_ARGUMENT)
        return 3;
    mp_result_free(NULL);
    mp_destroy(NULL);
    const uint8_t config[] = {0x0a, 1, '.', 0x1a, 4, 'n', 'u', 'l', 'l'};
    if (mp_create(config, sizeof config, &player, NULL) != MP_OK || !player)
        return 4;
    const uint8_t snap[] = {8, 42, 106, 0};
    const uint8_t *bytes = NULL;
    size_t size = 0;
    MpResult *result = NULL;
    if (mp_call(player, snap, sizeof snap, &result) || mp_result_bytes(result, &bytes, &size) || size < 4 ||
        memcmp(bytes, "\x08\x2a\x22", 3))
        return 5;
    mp_result_free(result);
    if (mp_call(player, bad, sizeof bad, &result) != MP_MALFORMED_REQUEST)
        return 6;
    const uint8_t mute[] = {98, 2, 8, 1};
    if (mp_call(player, mute, sizeof mute, &result))
        return 7;
    mp_result_free(result);
    if (mp_wait_events(player, 3000, &result) || mp_result_bytes(result, &bytes, &size) || !size)
        return 8;
    mp_result_free(result);
    if (mp_shutdown(player, 10000) || mp_call(player, snap, sizeof snap, &result) != MP_SHUT_DOWN)
        return 9;
    mp_destroy(player);
    return 0;
}
