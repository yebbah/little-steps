package app.littlesteps.family.web;

import org.springframework.core.env.Environment;
import org.springframework.core.env.Profiles;
import org.springframework.stereotype.Component;

/**
 * Stops the start when the demo flag is on outside the {@code local} and {@code test} profiles, and when a demo
 * reset is asked for without the flag (nothing is deleted then: the reset is a demo tool).
 */
@Component
class DemoGuard {

	DemoGuard(Environment env) {
		boolean on = env.getProperty("littlesteps.demo.enabled", Boolean.class, false);
		boolean reset = env.getProperty("littlesteps.demo.reset", Boolean.class, false);
		boolean allowed = env.acceptsProfiles(Profiles.of("local | test")) && !env.acceptsProfiles(Profiles.of("prod"));
		if (reset && !on) {
			throw new IllegalStateException(
					"littlesteps.demo.reset (LS_DEMO_RESET) needs littlesteps.demo.enabled (LS_DEMO) on. Nothing was changed.");
		}
		if (on && !allowed) {
			throw new IllegalStateException(
					"littlesteps.demo.enabled (LS_DEMO) is on, but the active profile is not local or test. Demo identity is never allowed in production.");
		}
	}

}
