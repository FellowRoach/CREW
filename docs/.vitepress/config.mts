import { defineConfig } from 'vitepress'

const githubRepository = process.env.GITHUB_REPOSITORY ?? 'joaofranciscoguarda/GDSQL-spin-off'
const [githubOwner, githubName] = githubRepository.split('/')

export default defineConfig({
  title: 'CREW',
  description: 'CREW — Content Resource Editing Workbench for Godot.',
  base: `/${githubName}/`,
  srcExclude: [
    'api/**',
    'zh/**',
  ],

  head: [
    ['meta', { name: 'theme-color', content: '#478CBF' }],
    ['meta', { name: 'og:type', content: 'website' }],
    ['meta', { name: 'og:title', content: 'CREW for Godot' }],
    ['meta', {
      name: 'og:description',
      content: 'Create, inspect, query, and use typed Godot Resource content with CREW.',
    }],
  ],

  themeConfig: {
    nav: [
      { text: 'Why CREW?', link: '/guide/why-crew' },
      { text: 'Guide', link: '/guide/getting-started' },
      { text: 'Architecture', link: '/architecture/core' },
      { text: 'Roadmap', link: '/development-roadmap' },
    ],
    sidebar: {
      '/guide/': [
        {
          text: 'Start here',
          items: [
            { text: 'Introduction', link: '/guide/introduction' },
            { text: 'About CREW', link: '/guide/about-crew' },
            { text: 'For coding agents', link: '/guide/agents' },
            { text: 'Why CREW?', link: '/guide/why-crew' },
            { text: 'Installation', link: '/guide/installation' },
            { text: 'Compatibility', link: '/guide/compatibility' },
            { text: 'Create your first project', link: '/guide/getting-started' },
            { text: 'Examples', link: '/guide/examples' },
            { text: 'Resource definitions', link: '/guide/resource-definitions' },
            { text: 'Project configuration', link: '/guide/configuration' },
          ],
        },
        {
          text: 'Author data',
          items: [
            { text: 'Resource workbench', link: '/guide/workbench' },
            { text: 'Query projections', link: '/guide/querying' },
            { text: 'Indexing and performance', link: '/guide/performance' },
            { text: 'Assets and localization', link: '/guide/assets-and-localization' },
          ],
        },
        {
          text: 'Use data at runtime',
          items: [
            { text: 'Runtime Resources', link: '/guide/runtime-resources' },
            { text: 'Content integration', link: '/guide/content-integration' },
            { text: 'Optional features', link: '/guide/optional-features' },
            { text: 'API reference', link: '/guide/api-reference' },
            { text: 'Troubleshooting', link: '/guide/troubleshooting' },
          ],
        },
        {
          text: 'Integrations',
          items: [
            { text: 'MCP integration', link: '/guide/mcp' },
          ],
        },
      ],
      '/architecture/': [
        {
          text: 'Architecture',
          items: [
            { text: 'Core boundaries', link: '/architecture/core' },
            { text: 'Glossary', link: '/architecture/glossary' },
            { text: 'Dependency map', link: '/architecture/mermaid-diagram' },
          ],
        },
      ],
    },
    socialLinks: [
      { icon: 'github', link: `https://github.com/${githubOwner}/${githubName}` },
    ],
    search: { provider: 'local' },
    footer: {
      message: 'Released under the MIT License.',
      copyright: 'Copyright © 2026-present CREW Contributors',
    },
  },
})
