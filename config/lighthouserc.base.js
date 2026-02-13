/**
 * Lighthouse CI Base Configuration (Reference Only)
 *
 * This file documents the configuration structure used by the collector.
 * The actual config is generated dynamically by collector/entrypoint.sh.
 *
 * Use this as a reference for available options and their defaults.
 */
module.exports = {
	ci: {
		collect: {
			// Number of Lighthouse runs per URL (median-run is used for aggregation)
			numberOfRuns: 5,

			// Local mode: serve static files
			// staticDistDir: "/app/dist",
			// isSinglePageApplication: true,

			// URLs to audit (paths for local mode, full URLs for remote mode)
			url: ["/"],

			settings: {
				// Desktop preset
				formFactor: "desktop",
				screenEmulation: {
					mobile: false,
					width: 1350,
					height: 940,
					deviceScaleFactor: 1,
					disabled: false,
				},
				throttling: {
					rttMs: 40,
					throughputKbps: 10240,
					cpuSlowdownMultiplier: 1,
					requestLatencyMs: 0,
					downloadThroughputKbps: 0,
					uploadThroughputKbps: 0,
				},
				output: ["html", "json"],
				chromeFlags: "--no-sandbox --disable-gpu --disable-dev-shm-usage",

				// Mobile preset (uncomment to use)
				// formFactor: "mobile",
				// throttling: {
				//     rttMs: 150,
				//     throughputKbps: 1638.4,
				//     cpuSlowdownMultiplier: 4,
				//     requestLatencyMs: 562.5,
				//     downloadThroughputKbps: 1474.56,
				//     uploadThroughputKbps: 675,
				// },
			},
		},

		upload: {
			target: "lhci",
			serverBaseUrl: "http://localhost:9001",
			// token: from LHCI_TOKEN env var
			ignoreDuplicateBuildFailure: true,
		},

		assert: {
			// Start with warnings only; tighten as baselines are established
			preset: "lighthouse:recommended",
			assertions: {
				"categories:performance": ["warn", { minScore: 0 }],
				"categories:accessibility": ["warn", { minScore: 0 }],
				"categories:best-practices": ["warn", { minScore: 0 }],
				"categories:seo": ["warn", { minScore: 0 }],
			},
		},
	},
};
