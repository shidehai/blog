import type { NextConfig } from "next";
import path from "node:path";
import { originHeaders } from "@blog/content-contracts/http-headers";
import { CMS_BASE_PATH } from "@blog/content-contracts/paths";

const config: NextConfig = {
  basePath: CMS_BASE_PATH,
  output: "standalone",
  outputFileTracingRoot: path.resolve(process.cwd(), ".."),
  transpilePackages: ["@blog/content-contracts", "@blog/markdown"],
  reactStrictMode: true,
  poweredByHeader: false,
  async headers() {
    return process.env.NODE_ENV === "production" ? originHeaders("cms") : [];
  },
  images: { unoptimized: true },
  eslint: { ignoreDuringBuilds: true },
};
export default config;
