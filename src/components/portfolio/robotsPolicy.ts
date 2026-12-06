// AI-training opt-out rules appended to robots.txt (src/pages/robots.txt.ts).
//
// Policy (2026-12-06): block crawlers that collect content to train AI models
// or build training datasets. Search engines (Googlebot, Bingbot) and AI
// search / user-requested fetchers (OAI-SearchBot, ChatGPT-User,
// Claude-SearchBot, Claude-User, PerplexityBot, ...) stay allowed, so the
// site remains findable and citable.
//
// robots.txt is a request, not enforcement: well-behaved crawlers honour it.
// Sources: platform.openai.com/docs/bots, Anthropic's crawler help article,
// Google's crawler docs (Google-Extended), each vendor's bot page.

export const aiTrainingCrawlers = [
  "GPTBot", // OpenAI, model training
  "ClaudeBot", // Anthropic, model training
  "anthropic-ai", // Anthropic, legacy token
  "Claude-Web", // Anthropic, legacy token
  "Google-Extended", // Google, Gemini training (does not affect Search)
  "Applebot-Extended", // Apple, model training (does not affect Siri/Spotlight search)
  "Meta-ExternalAgent", // Meta, model training
  "FacebookBot", // Meta, model training
  "Amazonbot", // Amazon, may be used for model training
  "cohere-training-data-crawler", // Cohere, model training
  "AI2Bot", // Allen Institute for AI, model training
  "PanguBot", // Huawei, model training
  "Bytespider", // ByteDance, model training
  "CCBot", // Common Crawl, public dataset widely used for training
  "Diffbot", // sells crawled data, incl. for AI
  "Omgilibot", // Webz.io, sells crawled data for AI
  "omgili", // Webz.io, legacy token
  "ImagesiftBot", // image dataset collection
  "Timpibot", // dataset collection for AI
];

export const robotsPolicy = `
# Opt out of AI training (IETF aipref draft; ignored by parsers that do not know it)
Content-Usage: train-ai=n

# AI training and dataset crawlers: no access
${aiTrainingCrawlers.map(bot => `User-agent: ${bot}`).join("\n")}
Disallow: /
`;
