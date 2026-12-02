<?php
declare(strict_types=1);

/**
 * Minimal Agora RTC token builder (AccessToken2, version "007").
 * Port of Agora's official RtcTokenBuilder2 - no composer dependency needed.
 * Only required when "App Certificate" is enabled in the Agora console.
 */
final class AgoraToken
{
    private const PRIV_JOIN_CHANNEL = 1;
    private const PRIV_PUBLISH_AUDIO = 2;
    private const PRIV_PUBLISH_VIDEO = 3;
    private const PRIV_PUBLISH_DATA = 4;
    private const SERVICE_RTC = 1;

    public static function rtc(string $appId, string $appCert, string $channel, int $uid, int $expireSeconds = 3600): string
    {
        if (!self::isUuid($appId) || !self::isUuid($appCert)) return '';

        $issueTs = time();
        $salt = random_int(1, 99999999);

        $privileges = [
            self::PRIV_JOIN_CHANNEL  => $expireSeconds,
            self::PRIV_PUBLISH_AUDIO => $expireSeconds,
            self::PRIV_PUBLISH_VIDEO => $expireSeconds,
            self::PRIV_PUBLISH_DATA  => $expireSeconds,
        ];
        ksort($privileges);
        $privPacked = self::u16(count($privileges));
        foreach ($privileges as $k => $v) $privPacked .= self::u16($k) . self::u32($v);

        $service = self::u16(self::SERVICE_RTC) . $privPacked . self::str($channel) . self::str($uid === 0 ? '' : (string)$uid);

        $data = self::str($appId) . self::u32($issueTs) . self::u32($expireSeconds) . self::u32($salt) . self::u16(1) . $service;

        $signing = hash_hmac('sha256', hash_hmac('sha256', $appCert, self::u32($issueTs), true), self::u32($salt), true);
        $signature = hash_hmac('sha256', $data, $signing, true);

        return '007' . base64_encode(zlib_encode(self::str($signature) . $data, ZLIB_ENCODING_DEFLATE));
    }

    private static function u16(int $v): string { return pack('v', $v); }
    private static function u32(int $v): string { return pack('V', $v); }
    private static function str(string $s): string { return self::u16(strlen($s)) . $s; }
    private static function isUuid(string $s): bool { return strlen($s) === 32 && ctype_xdigit($s); }
}
