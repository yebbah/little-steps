package app.littlesteps.shared.api;

import java.lang.annotation.Documented;
import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

/**
 * Marks a {@link DemoSeedContributor}: a bean only with the demo flag on, and only in {@code local} or
 * {@code test}, like the demo resolver. In {@code prod} no contributor exists.
 */
@Target(ElementType.TYPE)
@Retention(RetentionPolicy.RUNTIME)
@Documented
@Component
@Profile({ "local", "test" })
@ConditionalOnProperty(name = "littlesteps.demo.enabled", havingValue = "true")
public @interface DemoSeed {

}
