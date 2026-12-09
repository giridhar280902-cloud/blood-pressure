package com.pressurepoint.bloodpressure;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;

@Component
public class SecurityHeadersFilter extends OncePerRequestFilter {

    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain filterChain
    ) throws ServletException, IOException {

        response.setHeader("X-Frame-Options", "DENY");

        response.setHeader(
                "X-Content-Type-Options", "nosniff");

        response.setHeader(
                "Content-Security-Policy",
                "default-src 'self'; " +
                "script-src 'self'; " +
                "style-src 'self' 'unsafe-inline'; " +
                "img-src 'self' data:; " +
                "object-src 'none'; " +
                "frame-ancestors 'none'; " +
                "base-uri 'self'; " +
                "form-action 'self'");

        response.setHeader(
                "Cache-Control", "no-store, no-cache, must-revalidate");

        response.setHeader("Pragma", "no-cache");

        response.setHeader("Expires", "0");

        response.setHeader(
                "Permissions-Policy",
                "camera=(), microphone=(), geolocation=()");

        response.setHeader(
                "Referrer-Policy", "no-referrer");

        response.setHeader(
                "Cross-Origin-Embedder-Policy", "require-corp");

        response.setHeader(
                "Cross-Origin-Opener-Policy", "same-origin");

        response.setHeader(
                "Cross-Origin-Resource-Policy", "same-origin");

        filterChain.doFilter(request, response);
    }
}