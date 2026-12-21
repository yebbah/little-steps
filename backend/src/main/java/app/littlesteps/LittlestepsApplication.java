package app.littlesteps;

import java.util.function.Consumer;
import java.util.function.UnaryOperator;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.WebApplicationType;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.scheduling.annotation.EnableAsync;

@SpringBootApplication
@EnableAsync
public class LittlestepsApplication {

	public static void main(String[] args) {
		Integer exit = start(args, System::getenv, application -> {
		});
		if (exit != null) {
			System.exit(exit);
		}
	}

	/**
	 * Starts the app. A normal start returns {@code null} and keeps running. A demo reset (see {@link DemoReset}) runs
	 * without a web server and returns the exit code to leave with: the application's own exit code, or 1 when the
	 * start or the reset failed.
	 */
	static Integer start(String[] args, UnaryOperator<String> env, Consumer<SpringApplication> customize) {
		SpringApplication application = new SpringApplication(LittlestepsApplication.class);
		customize.accept(application);
		if (!DemoReset.requested(args, env)) {
			application.run(args);
			return null;
		}
		// A demo reset (deploy/dev-seed.sh --reset) does its work in a runner, then exits: no web server.
		application.setWebApplicationType(WebApplicationType.NONE);
		try {
			return SpringApplication.exit(application.run(args));
		}
		catch (Exception ex) {
			return 1;
		}
	}

}
