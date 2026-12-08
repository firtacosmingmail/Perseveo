/**
 * The app's mountain-and-flag mark on its night-sky tile. Geometry from
 * assets/icon/icon_foreground.svg (the same art as docs/store/feature-graphic.svg).
 */
export function Mark({ size = 120 }: { size?: number }) {
  return (
    <svg
      className="mark"
      width={size}
      height={size}
      viewBox="0 0 1024 1024"
      role="img"
      aria-label="Perseveo logo: a mountain with a trail and a flag on top"
    >
      <defs>
        <linearGradient id="mark-sky" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor="#2A2456" />
          <stop offset="1" stopColor="#1A1730" />
        </linearGradient>
        <linearGradient id="mark-mountain" gradientUnits="userSpaceOnUse" x1="0" y1="316" x2="0" y2="1080">
          <stop offset="0" stopColor="#6A55E0" />
          <stop offset="1" stopColor="#332A7A" />
        </linearGradient>
        <clipPath id="mark-tile">
          <rect width="1024" height="1024" rx="232" />
        </clipPath>
        <clipPath id="mark-mc">
          <path d="M20 1080 L478 368 Q512 316 546 368 L1004 1080 Z" />
        </clipPath>
      </defs>
      <g clipPath="url(#mark-tile)">
        <rect width="1024" height="1024" fill="url(#mark-sky)" />
        <g fill="#FFFFFF">
          <circle cx="170" cy="190" r="10" fillOpacity="0.5" />
          <circle cx="840" cy="150" r="8" fillOpacity="0.4" />
          <circle cx="880" cy="420" r="7" fillOpacity="0.35" />
          <circle cx="130" cy="470" r="7" fillOpacity="0.3" />
        </g>
        <g transform="translate(512 512) scale(0.6667) translate(-512 -512)">
          <path d="M20 1080 L478 368 Q512 316 546 368 L1004 1080 Z" fill="url(#mark-mountain)" />
          <rect x="0" y="0" width="512" height="1080" fill="#FFFFFF" fillOpacity="0.07" clipPath="url(#mark-mc)" />
          <path d="M525.0 980.6 L325.0 869.4" stroke="#2EC4B6" strokeWidth="62" strokeLinecap="round" />
          <path d="M327.7 836.7 L662.3 718.3" stroke="#4CC9F0" strokeWidth="62" strokeLinecap="round" />
          <path d="M662.9 690.0 L452.1 605.0" stroke="#A57BFF" strokeWidth="62" strokeLinecap="round" />
          <path d="M449.2 569.3 L545.8 510.7" stroke="#F15BB5" strokeWidth="62" strokeLinecap="round" />
          <path d="M554.1 459.5 L537.9 440.5" stroke="#FFFFFF" strokeOpacity="0.3" strokeWidth="62" strokeLinecap="round" />
          <rect x="501" y="186" width="22" height="170" rx="11" fill="#FFFFFF" />
          <path
            d="M518 194 L636 234 Q650 240 636 248 L518 292 Z"
            fill="#FFC93C"
            stroke="#FFC93C"
            strokeWidth="14"
            strokeLinejoin="round"
          />
        </g>
      </g>
    </svg>
  );
}
