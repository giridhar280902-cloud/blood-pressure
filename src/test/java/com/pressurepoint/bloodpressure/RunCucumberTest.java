package com.pressurepoint.bloodpressure;

import org.junit.platform.suite.api.ConfigurationParameter;
import org.junit.platform.suite.api.IncludeEngines;
import org.junit.platform.suite.api.SelectClasspathResource;
import org.junit.platform.suite.api.Suite;

@Suite
@IncludeEngines("cucumber")
@SelectClasspathResource("features")
@ConfigurationParameter(key = "cucumber.glue",
        value = "com.pressurepoint.bloodpressure")
@ConfigurationParameter(key = "cucumber.plugin",
        value = "pretty,html:target/cucumber-report.html")
public class RunCucumberTest {
}