package app.littlesteps;

import java.util.function.UnaryOperator;
import java.util.regex.Pattern;

import org.springframework.boot.DefaultApplicationArguments;

/**
 * Whether the app was started to reset the demo data (Story 25.5). It is read before the context exists, because a
 * reset runs without a web server and exits when it is done. Sources, first match wins: the argument
 * {@code --littlesteps.demo.reset=...}, the system property {@code -Dlittlesteps.demo.reset=...}, the key in
 * {@code SPRING_APPLICATION_JSON} (or the property {@code spring.application.json}), and the environment variable
 * {@code LS_DEMO_RESET}.
 */
final class DemoReset {

	static final String PROPERTY = "littlesteps.demo.reset";

	private static final Pattern IN_JSON = Pattern
		.compile("\"littlesteps\\.demo\\.reset\"\\s*:\\s*\"?(true|false)\"?", Pattern.CASE_INSENSITIVE);

	private DemoReset() {
	}

	static boolean requested(String[] args, UnaryOperator<String> env) {
		var option = new DefaultApplicationArguments(args).getOptionValues(PROPERTY);
		if (option != null && !option.isEmpty()) {
			return isTrue(option.get(option.size() - 1));
		}
		String property = System.getProperty(PROPERTY);
		if (property != null) {
			return isTrue(property);
		}
		for (String json : new String[] { System.getProperty("spring.application.json"), env.apply("SPRING_APPLICATION_JSON") }) {
			if (json != null) {
				var match = IN_JSON.matcher(json);
				if (match.find()) {
					return isTrue(match.group(1));
				}
			}
		}
		return isTrue(env.apply("LS_DEMO_RESET"));
	}

	private static boolean isTrue(String value) {
		return value != null && "true".equalsIgnoreCase(value.trim());
	}

}
