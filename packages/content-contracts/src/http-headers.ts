/** Origin response policies for the production blog and writing studio. */
export function originHeaders(app: "site" | "cms") {
  const csp = [
    "default-src 'self'",
    "base-uri 'self'",
    "object-src 'none'",
    "form-action 'self'",
    "frame-ancestors 'none'",
    "img-src 'self' data: https:",
    "font-src 'self'",
    "style-src 'self' 'unsafe-inline'",
    "script-src 'self' 'unsafe-inline'",
    "connect-src 'self'",
    ...(app === "site"
      ? ["worker-src 'self' blob:", "manifest-src 'self'"]
      : []),
  ];
  return [
    {
      source: "/:path*",
      headers: [
        { key: "Content-Security-Policy", value: csp.join("; ") },
        {
          key: "Strict-Transport-Security",
          value: "max-age=31536000; includeSubDomains",
        },
        { key: "X-Content-Type-Options", value: "nosniff" },
        { key: "X-Frame-Options", value: "DENY" },
        { key: "Referrer-Policy", value: "strict-origin-when-cross-origin" },
        {
          key: "Permissions-Policy",
          value: "camera=(), geolocation=(), microphone=(), payment=(), usb=()",
        },
        ...(app === "cms"
          ? [{ key: "X-Robots-Tag", value: "noindex, nofollow" }]
          : [
              { key: "Cross-Origin-Opener-Policy", value: "same-origin" },
              { key: "Cross-Origin-Resource-Policy", value: "same-origin" },
            ]),
      ],
    },
    // Next owns immutable caching for fingerprinted assets. Everything else
    // can change or be withdrawn without changing its URL.
    {
      source: "/:path((?!_next/static/).*)",
      headers: [{ key: "Cache-Control", value: "private, no-store" }],
    },
  ];
}
