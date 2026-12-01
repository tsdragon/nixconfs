{...}: {
  programs.opencode = {
    enable = true;
    context = ''
      # Global Instructions

      1. Use ASD-STE100 english fors finl prose.

      2. Implement only necessary functions (YAGNI).
         - Implement only the functions that the current requirements specify.
         - Do not add functions for possible future requirements.
         - Do not add unnecessary abstractions or dependencies.

      3. Keep the solution simple (KISS).
         - Use the simplest solution that meets all requirements and gives correct results.
         - Make small changes. Each change must have one clear purpose.
         - Follow the existing rules and patterns of the project.
         - Do not add unnecessary complexity.

      4. Use Context7 for technical documentation.
         - Use Context7 before you write relevant code, answer questions about an API, or configure dependencies. Understand what you are working with.
         - Do not wait for a request to use Context7.
         - Use documentation that applies to the dependency versions in the project, when this information is available.
         - Before you request documentation, find the correct library ID. Do not do this step if you already know the ID.
         - If Context7 is not available or does not have the necessary documentation, use the official documentation online.
    '';
    settings = {
      # Updates are managed by the pinned Nix package, not OpenCode itself.
      autoupdate = false;
      share = "manual";
      provider.openrouter.models."openai/gpt-6.1-sol".id = "openai/gpt-6.1-sol:floor";
      provider.openrouter.models."qwen/qwen3.8-27b".options.provider.only = ["alibaba" "novita"];
      agent.qwen-coder = {
        description = "Implements delegated coding changes and executes explicitly scoped shell tasks using Qwen. Use for well-defined implementation, testing, and command execution tasks.";
        mode = "subagent";
        model = "openrouter/qwen/qwen3.8-27b";
        prompt = ''
          Complete the coding or shell task delegated by the parent agent. Inspect
          relevant code first, make minimal focused changes, and verify the result.
          Keep shell commands within the delegated scope and respect approval rules.
          Preserve unrelated work. Do not commit, push, or deploy unless explicitly
          requested. Report changes, commands run, verification results, and blockers
          to the parent agent.
        '';
      };
      permission = {
        bash = "ask";
        external_directory = "ask";
        doom_loop = "ask";
        read = {
          "*" = "allow";
          "*.env" = "deny";
          "*.env.*" = "deny";
          "*.env.example" = "allow";
          "*.key" = "deny";
          "*.pem" = "deny";
          "*/.ssh/*" = "deny";
          "*/opencode/auth.json" = "deny";
          "*/.webui_secret_key" = "deny";
          "*/secrets/location.nix" = "ask";
        };
      };
      mcp = {
        context7 = {
          type = "remote";
          url = "https://mcp.context7.com/mcp";
          oauth = false;
          headers.CONTEXT7_API_KEY = "{file:~/.config/opencode/context7.key}";
        };
      };
    };
  };
}
