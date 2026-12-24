#include <mka_player_c.h>

int main(void)
{
    MpCore* player = NULL;
    const uint8_t bad[] = {0xff, 0xff, 0xff};
    if (mp_abi_version() != 1)
        return 1;
    if (mp_create(bad, sizeof bad, &player, NULL) != MP_MALFORMED_REQUEST || player)
        return 2;
    if (mp_result_bytes(NULL, NULL, NULL) != MP_INVALID_ARGUMENT)
        return 3;
    mp_result_free(NULL);
    mp_destroy(NULL);
    return 0;
}
