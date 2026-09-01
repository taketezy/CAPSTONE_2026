#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
UI Rendering Engine V2 (Figma-based, No Emojis)
Created: 2026-05-18
Role: Pygame-based UI drawing utility that strictly follows the Figma design without icons.
"""

import pygame
import math
import datetime
import os
import time

# ──────────────────────────────────────────────
# Figma-based Color Palette
# ──────────────────────────────────────────────
C_WHITE       = (255, 255, 255)
C_BG          = (255, 255, 255)
C_HEADER_LINE = (224, 228, 234) # #E0E4EA
C_DIVIDER     = (231, 233, 238) # #E7E9EE
C_PANEL_BG    = (248, 249, 251) # #F8F9FB

C_BLUE_BADGE_BG     = (234, 238, 252) # #EAEEFC
C_BLUE_BADGE_BORDER = (194, 206, 246) # #C2CEF6
C_BLUE_TEXT         = (63, 122, 240)  # #3F7AF0

C_STATUS_RED_BG     = (254, 235, 235) # #FEEBEB
C_STATUS_RED_BORDER = (244, 192, 192) # #F4C0C0
C_STATUS_RED_TEXT   = (237, 66, 66)   # #ED4242

C_STATUS_GREEN_BG     = (231, 247, 238) # #E7F7EE
C_STATUS_GREEN_BORDER = (175, 230, 197) # #AFE6C5
C_STATUS_GREEN_TEXT   = (44, 183, 109)  # #2CB76D

C_STATUS_ORANGE_BG     = (255, 243, 231) # #FFF3E7
C_STATUS_ORANGE_BORDER = (244, 189, 122) # #F4BD7A
C_STATUS_ORANGE_TEXT   = (244, 138, 41)  # #F48A29

C_TEXT_DARK   = (26, 30, 40)    # #1A1E28
C_TEXT_MUTED  = (155, 163, 178) # #9BA3B2
C_TEXT_FOOTER = (101, 110, 129) # #656E81

SCREEN_W, SCREEN_H = 800, 480
HEADER_H = 44
FOOTER_H = 34

class UIRendererV2:
    def __init__(self):
        self.fonts = self.load_fonts()

    def load_fonts(self):
        """Prioritize Nanum fonts for Hangul support on Raspberry Pi."""
        candidates = [
            "/usr/share/fonts/truetype/nanum/NanumGothic.ttf",      # RPi Standard
            "/usr/share/fonts/truetype/nanum/NanumGothicBold.ttf",  # RPi Bold
            "C:/Windows/Fonts/malgun.ttf",                         # Windows (Malgun Gothic)
            "C:/Windows/Fonts/arial.ttf",                          # Windows Fallback
            "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
        ]
        
        selected_font = None
        for p in candidates:
            if os.path.exists(p):
                selected_font = p
                break

        def make(size, bold=False):
            if selected_font:
                try:
                    # If we found Nanum but need bold, check if the bold version exists
                    if bold and "NanumGothic.ttf" in selected_font:
                        bold_path = selected_font.replace("Gothic.ttf", "GothicBold.ttf")
                        if os.path.exists(bold_path):
                            return pygame.font.Font(bold_path, size)
                    return pygame.font.Font(selected_font, size)
                except:
                    pass
            # Final fallback to system sans-serif with Hangul-compatible family names
            return pygame.font.SysFont("notosanscjkkr,nanumgothic,malgungothic,arial", size, bold=bold)

        return {
            "panel_h":make(16, bold=True),
            "h1":     make(13, bold=True),
            "h2":     make(12, bold=True),
            "badge":  make(11, bold=True),
            "time":   make(13, bold=False),
            "body_b": make(13, bold=True),
            "body":   make(10, bold=False),
            "status": make(9, bold=True),
            "footer": make(11, bold=False),
            "count":  make(10, bold=True),
            "sched":  make(10, bold=False),
            "lg":     make(30, bold=True),
            "xl":     make(44, bold=True),
        }

    @staticmethod
    def draw_rounded_rect(surf, color, rect, radius=12, border=0, border_color=None):
        pygame.draw.rect(surf, color, rect, border_radius=radius)
        if border and border_color:
            pygame.draw.rect(surf, border_color, rect, border, border_radius=radius)

    @staticmethod
    def draw_text_centered(surf, font, text, color, cx, cy):
        s = font.render(text, True, color)
        r = s.get_rect(center=(cx, cy))
        surf.blit(s, r)

    @staticmethod
    def draw_text(surf, font, text, color, x, y):
        s = font.render(text, True, color)
        surf.blit(s, (x, y))

    @staticmethod
    def draw_checkmark(surf, cx, cy, r, color, bg, tick=1.0):
        pygame.draw.circle(surf, bg, (cx, cy), r)
        pygame.draw.circle(surf, color, (cx, cy), r, 3)
        if tick <= 0: return
        p1 = (cx - r * 0.38, cy)
        p2 = (cx - r * 0.08, cy + r * 0.32)
        p3 = (cx + r * 0.40, cy - r * 0.30)
        progress = min(tick, 1.0)
        if progress < 0.5:
            t = progress / 0.5
            mid = (p1[0] + (p2[0]-p1[0])*t, p1[1] + (p2[1]-p1[1])*t)
            pygame.draw.line(surf, color, p1, mid, 4)
        else:
            t = (progress - 0.5) / 0.5
            mid2 = (p2[0] + (p3[0]-p2[0])*t, p2[1] + (p3[1]-p2[1])*t)
            pygame.draw.line(surf, color, p1, p2, 4)
            pygame.draw.line(surf, color, p2, mid2, 4)

    def draw_header(self, surf, mode, power=26.0):
        pygame.draw.rect(surf, C_WHITE, (0, 0, SCREEN_W, HEADER_H))
        pygame.draw.line(surf, C_HEADER_LINE, (0, 43), (SCREEN_W, 43), 1)
        
        # Mode Badge
        badge_text = "Item Detection Mode" if mode == "detection" else "Item Registration Mode"
        if mode == "idle": badge_text = "System Idle"
        
        bw = self.fonts["badge"].size(badge_text)[0] + 24
        bh, bx, by = 26, 12, 9
        self.draw_rounded_rect(surf, C_BLUE_BADGE_BG, (bx, by, bw, bh), 13, border=1, border_color=C_BLUE_BADGE_BORDER)
        pygame.draw.circle(surf, C_BLUE_TEXT, (bx + 10, by + 13), 3.5)
        s = self.fonts["badge"].render(badge_text, True, C_BLUE_TEXT)
        surf.blit(s, (bx + 20, by + (bh - s.get_height()) // 2))
        
        # Power Display (New)
        p_text = f"RF Power: {power:.1f} dBm"
        pw = self.fonts["badge"].size(p_text)[0] + 20
        px = bx + bw + 10
        self.draw_rounded_rect(surf, C_PANEL_BG, (px, by, pw, bh), 13, border=1, border_color=C_HEADER_LINE)
        ps = self.fonts["badge"].render(p_text, True, C_TEXT_MUTED)
        surf.blit(ps, (px + 10, by + (bh - ps.get_height()) // 2))
        
        now = datetime.datetime.now().strftime("%H:%M")
        time_s = self.fonts["time"].render(now, True, C_TEXT_FOOTER)
        surf.blit(time_s, (SCREEN_W - time_s.get_width() - 15, 14))

    def draw_footer(self, surf, mode, detected_count=0, total_count=0):
        fy = SCREEN_H - FOOTER_H
        pygame.draw.rect(surf, C_PANEL_BG, (0, fy, SCREEN_W, FOOTER_H))
        pygame.draw.line(surf, C_HEADER_LINE, (0, fy), (SCREEN_W, fy), 1)
        status_text = f"Raspberry Pi  ·  {mode.capitalize()} Mode"
        s_left = self.fonts["footer"].render(status_text, True, C_TEXT_MUTED)
        surf.blit(s_left, (14, fy + 11))
        count_text = f"{detected_count} / {total_count} items detected"
        s_mid = self.fonts["footer"].render(count_text, True, C_TEXT_FOOTER)
        surf.blit(s_mid, (SCREEN_W // 2 - s_mid.get_width() // 2, fy + 11))
        s_light = self.fonts["footer"].render("LIGHT", True, C_TEXT_FOOTER)
        surf.blit(s_light, (SCREEN_W - 86, fy + 11))
        pygame.draw.circle(surf, C_BLUE_TEXT, (SCREEN_W - 35, fy + 17), 4)

    def draw_item_card(self, surf, x, y, width, name, epc, is_detected, is_scheduled=False):
        """Draw a single item card (No Icon)"""
        height = 58
        if is_detected:
            side_color, bg_color, border_color, status_text = C_STATUS_GREEN_TEXT, C_STATUS_GREEN_BG, C_STATUS_GREEN_BORDER, "Detected"
        else:
            # Both essential and scheduled items use RED when missing
            side_color, bg_color, border_color, status_text = C_STATUS_RED_TEXT, C_STATUS_RED_BG, C_STATUS_RED_BORDER, "Missing"

        self.draw_rounded_rect(surf, bg_color, (x, y, width, height), 10, border=1, border_color=border_color)
        self.draw_rounded_rect(surf, side_color, (x, y, 3, height), 10)
        
        # Text alignment (Moved left as icon is removed)
        name_s = self.fonts["body_b"].render(name, True, C_TEXT_DARK)
        surf.blit(name_s, (x + 18, y + 12))
        epc_s = self.fonts["body"].render(f"EPC: {epc}", True, C_TEXT_MUTED)
        surf.blit(epc_s, (x + 18, y + 29))

        pw, ph = 64, 20
        px, py = x + width - pw - 12, y + 17
        self.draw_rounded_rect(surf, bg_color, (px, py, pw, ph), 10, border=1, border_color=border_color)
        pygame.draw.circle(surf, side_color, (px + 8, py + 10), 3)
        st_s = self.fonts["status"].render(status_text, True, side_color)
        surf.blit(st_s, (px + 16, py + (ph - st_s.get_height()) // 2))

    def draw_registration_screen(self, surf, state, tag_id, check_tick=1.0):
        cx, cy = SCREEN_W // 2, (HEADER_H + (SCREEN_H - FOOTER_H)) // 2
        if state == "idle":
            pulse = (math.sin(time.time() * 3) + 1) / 2
            pygame.draw.circle(surf, (*C_BLUE_TEXT, 50), (cx, cy - 30), int(68 + pulse * 8), 2)
            pygame.draw.circle(surf, C_BLUE_BADGE_BG, (cx, cy - 30), 60)
            pygame.draw.circle(surf, C_BLUE_TEXT, (cx, cy - 30), 60, 2)
            for i, r in enumerate([18, 28, 38]):
                pygame.draw.arc(surf, C_BLUE_TEXT, (cx - r, cy - 30 - r - 8, r*2, r*2), math.radians(210), math.radians(330), 2)
            self.draw_text_centered(surf, self.fonts["body_b"], "Place RFID tag near reader", C_TEXT_MUTED, cx, cy + 55)
        elif state == "duplicate":
            cw, ch = 540, 260
            rx, ry = cx - cw // 2, cy - ch // 2
            self.draw_rounded_rect(surf, C_STATUS_ORANGE_BG, (rx, ry, cw, ch), 20, 2, C_STATUS_ORANGE_BORDER)
            self.draw_text_centered(surf, self.fonts["lg"], "Already Registered", C_STATUS_ORANGE_TEXT, cx, ry + 125)
            self.draw_text_centered(surf, self.fonts["body_b"], f"TAG ID : {tag_id or '----'}", C_TEXT_DARK, cx, ry + ch - 40)
        else:
            cw, ch = 540, 260
            rx, ry = cx - cw // 2, cy - ch // 2
            self.draw_rounded_rect(surf, C_STATUS_GREEN_BG, (rx, ry, cw, ch), 20, 2, C_STATUS_GREEN_BORDER)
            self.draw_checkmark(surf, cx, ry + 65, 35, C_STATUS_GREEN_TEXT, C_STATUS_GREEN_BG, tick=check_tick)
            self.draw_text_centered(surf, self.fonts["lg"], "Tag Recognized", C_STATUS_GREEN_TEXT, cx, ry + 125)
            self.draw_text_centered(surf, self.fonts["body_b"], f"TAG ID : {tag_id or '----'}", C_TEXT_DARK, cx, ry + ch - 40)

    def draw_detection_screen(self, surf, summary, essential_items, scheduled_items, inventory_map, active_schedule):
        pygame.draw.line(surf, C_DIVIDER, (396, 52), (396, 428), 1)
        
        # --- Essential Items Panel ---
        pygame.draw.rect(surf, C_PANEL_BG, (0, 44, 396, 32))
        # Removed "⚠" icon, moved text left and increased size
        self.draw_text(surf, self.fonts["panel_h"], "Essential Items", C_TEXT_DARK, 18, 51)
        
        detected_set = set(summary['detected'])
        missing_essentials = [item for item in essential_items if item[0] not in detected_set]
        
        # Adjust badge position based on new text width
        tw = self.fonts["panel_h"].size("Essential Items")[0]
        bx, by = 18 + tw + 10, 53
        self.draw_rounded_rect(surf, C_STATUS_RED_BG, (bx, by, 22, 16), 8, border=1, border_color=C_STATUS_RED_BORDER)
        c_s = self.fonts["count"].render(str(len(missing_essentials)), True, C_STATUS_RED_TEXT)
        surf.blit(c_s, (bx + 11 - c_s.get_width()//2, by + 8 - c_s.get_height()//2))
        self.draw_text(surf, self.fonts["body"], "not detected", C_TEXT_MUTED, bx + 28, 54)
        
        # --- Scheduled Items Panel ---
        pygame.draw.rect(surf, C_PANEL_BG, (397, 44, 403, 32))
        # Removed "📅" icon, moved text left and increased size
        self.draw_text(surf, self.fonts["panel_h"], "Scheduled Items", C_TEXT_DARK, 411, 51)
        
        missing_scheduled = [item for item in scheduled_items if item[0] not in detected_set]
        
        # Adjust badge position based on new text width
        tw2 = self.fonts["panel_h"].size("Scheduled Items")[0]
        bx2, by2 = 411 + tw2 + 10, 53
        self.draw_rounded_rect(surf, C_STATUS_RED_BG, (bx2, by2, 22, 16), 8, border=1, border_color=C_STATUS_RED_BORDER)
        c_s = self.fonts["count"].render(str(len(missing_scheduled)), True, C_STATUS_RED_TEXT)
        surf.blit(c_s, (bx2 + 11 - c_s.get_width()//2, by2 + 8 - c_s.get_height()//2))

        for i, (epc, name) in enumerate(essential_items[:5]):
            self.draw_item_card(surf, 12, 84 + i * 66, 372, name, epc, epc in detected_set, False)

        if active_schedule:
            pygame.draw.rect(surf, C_PANEL_BG, (409, 82, 379, 26), border_radius=6)
            
            # Draw Name (Bigger/Bolder)
            name_s = self.fonts["body_b"].render(active_schedule['name'], True, C_TEXT_DARK)
            surf.blit(name_s, (417, 87))
            
            # Draw Details (Smaller, skip empty fields)
            details = []
            if active_schedule.get('days'):
                details.append(active_schedule['days'])
            if active_schedule.get('time'):
                details.append(active_schedule['time'])
                
            if details:
                detail_str = "  ·  " + "  ·  ".join(details)
                detail_s = self.fonts["sched"].render(detail_str, True, C_TEXT_FOOTER)
                # Center detail text vertically relative to the name text
                detail_y = 87 + (name_s.get_height() - detail_s.get_height()) // 2 + 1
                surf.blit(detail_s, (417 + name_s.get_width(), detail_y))
            
            for i, (epc, name) in enumerate(scheduled_items[:4]):
                self.draw_item_card(surf, 409, 116 + i * 66, 379, name, epc, epc in detected_set, True)
        else:
            self.draw_text_centered(surf, self.fonts["body"], "No active schedule", C_TEXT_MUTED, 600, 150)
