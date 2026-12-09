package com.pressurepoint.bloodpressure;

import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.mock.web.MockFilterChain;

import static org.junit.jupiter.api.Assertions.*;

class SecurityHeadersFilterTest {

    @Test
    void shouldApplySecurityHeaders() throws Exception {

        SecurityHeadersFilter filter =
                new SecurityHeadersFilter();

        MockHttpServletRequest request =
                new MockHttpServletRequest("GET", "/");

        MockHttpServletResponse response =
                new MockHttpServletResponse();

        MockFilterChain chain =
                new MockFilterChain();

        filter.doFilter(request, response, chain);

        assertEquals("DENY",
                response.getHeader("X-Frame-Options"));

        assertEquals("nosniff",
                response.getHeader("X-Content-Type-Options"));

        assertNotNull(
                response.getHeader("Content-Security-Policy"));

        assertTrue(response.getHeader("Cache-Control")
                .contains("no-store"));

        assertNotNull(
                response.getHeader("Permissions-Policy"));

        assertEquals("require-corp",
                response.getHeader(
                        "Cross-Origin-Embedder-Policy"));

        assertEquals("same-origin",
                response.getHeader(
                        "Cross-Origin-Opener-Policy"));

        assertEquals("same-origin",
                response.getHeader(
                        "Cross-Origin-Resource-Policy"));

        assertNotNull(chain.getRequest());
    }
}