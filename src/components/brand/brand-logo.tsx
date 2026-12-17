import Image from "next/image";

import { APP_NAME } from "@/lib/brand";

/** The ANKYRIA mark (public/brand/logo.png, 192×192, rounded corners baked in). */
export function BrandLogo({
  size = 32,
  className,
}: {
  size?: number;
  className?: string;
}) {
  return (
    <Image
      src="/brand/logo.png"
      alt={APP_NAME}
      width={size}
      height={size}
      className={className}
      priority
    />
  );
}
