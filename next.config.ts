import type { NextConfig } from "next"
import { withWorkflow } from "workflow/next"

const nextConfig: NextConfig = {
  agentRules: false,
  outputFileTracingIncludes: {
    "/api/**/*": ["./server/apple-root-certificates/*.cer"],
  },
}

export default withWorkflow(nextConfig)
