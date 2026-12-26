import org.gradle.api.tasks.testing.AbstractTestTask
import org.gradle.api.tasks.testing.logging.TestExceptionFormat

// By default Gradle names a failed test but not the reason. CI logs need both.
allprojects {
    tasks.withType<AbstractTestTask>().configureEach {
        testLogging.exceptionFormat = TestExceptionFormat.FULL
    }
}
