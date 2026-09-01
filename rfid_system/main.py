#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
RFID-based Belongings Management System - Main Orchestrator
Created: 2026-05-10
Role: Module integration, mode transition control, Pygame UI execution
"""

import threading
import time
import datetime
import sys
import pygame
import serial

from modules.registration_manager import RegistrationManager
from modules.detection_manager import DetectionManager
from modules.firebase_handler import FirebaseHandler
from modules.schedule_manager import ScheduleManager
from utils.ui_renderer_v2 import UIRendererV2 as UIRenderer, C_BG
from utils.logger import setup_logger

logger = setup_logger(__name__)

# [MEMORY.md] Serial Settings
import platform
if platform.system() == "Windows":
    SERIAL_PORT = 'COM4'
elif platform.system() == "Darwin": # macOS
    SERIAL_PORT = '/dev/cu.usbserial-0001'
else: # Linux/RPi
    SERIAL_PORT = '/dev/ttyACM0'

BAUD_RATE      = 38400

class MainApp:
    def __init__(self):
        # 1. Initialize System State
        self.current_mode = "idle"  # idle, registration, detection
        self.is_running = True
        self._mode_lock = threading.Lock()
        
        # Hardware States
        self.current_power = 25.0 # Max Power (25dBm for FM-50X)
        
        # Detection States
        self.essential_tags = []
        self.category_tags = []
        self.active_schedule_name = "None"
        self.active_schedule_info = None # For V2 UI (days, time)
        
        # Animation States
        self.reg_check_tick = 0.0
        self.last_detected_tag_in_reg = None
        
        # 2. Initialize UI
        pygame.init()
        self.screen = pygame.display.set_mode((800, 480))
        pygame.display.set_caption("RFID Management System")
        self.clock = pygame.time.Clock()
        self.ui_renderer = UIRenderer()
        
        # 3. Initialize Hardware (Serial)
        try:
            self.ser = serial.Serial(SERIAL_PORT, BAUD_RATE, timeout=0.1)
            logger.info(f"Connected to RFID Reader on {SERIAL_PORT}")
            # Set initial power and sensitivity
            self.init_reader_settings()
        except Exception as e:
            logger.error(f"Failed to open serial port {SERIAL_PORT}: {e}")
            self.ser = None

        # 4. Prepare Module Instances
        self.registration_mgr = RegistrationManager(self.ser)
        self.detection_mgr = DetectionManager(self.ser)
        self.schedule_mgr = ScheduleManager()
        self.firebase_handler = FirebaseHandler()
        
        # 5. Set Up Inter-module Connections
        self.firebase_handler.set_schedule_manager(self.schedule_mgr)
        self.schedule_mgr.set_trigger_callback(self.mode_change_callback)
        self.registration_mgr.set_firebase_handler(self.firebase_handler)

    def init_reader_settings(self):
        """Initialize FM-50X Reader Settings"""
        if not self.ser or not self.ser.is_open:
            return
            
        from modules.rfid_protocol import RFIDProtocol
        
        # FM-50X is ASCII based
        # 1. Get Module Version to verify connection
        self.ser.write(RFIDProtocol.build_frame(RFIDProtocol.CMD_GET_MODULE_INFO))
        logger.info("[Hardware] Requested FM-50X Module Info")
        time.sleep(0.1)
        
        # 2. Set Power if needed
        frame_power = RFIDProtocol.build_set_power_frame(self.current_power)
        self.ser.write(frame_power)
        logger.info(f"[Hardware] Initial RF Power set to: {self.current_power} dBm")

    def update_reader_power(self):
        """Update reader power (called from UI)"""
        if self.ser and self.ser.is_open:
            from modules.rfid_protocol import RFIDProtocol
            # FM-50X power setting (Assuming 'N' command)
            frame = RFIDProtocol.build_set_power_frame(self.current_power)
            self.ser.write(frame)
            logger.info(f"[Hardware] RF Power update requested: {self.current_power} dBm")

    def firebase_mode_listener(self):
        """Thread to monitor Firebase data changes"""
        print("[System] Firebase listener thread started...")
        self.firebase_handler.set_mode_callback(self.mode_change_callback)
        self.firebase_handler.listen_to_all()

    def mode_change_callback(self, new_mode):
        """Thread-safe mode change callback"""
        try:
            with self._mode_lock:
                if self.current_mode == new_mode:
                    return
                print(f"[System] Mode Change Detected: {self.current_mode} -> {new_mode}")
                self.current_mode = new_mode
                # Reset animation states on mode change
                self.reg_check_tick = 0.0
                self.last_detected_tag_in_reg = None
            
            # Stop previous operations
            self.stop_all_modules()
            
            # Start new mode
            if new_mode == "registration":
                self.start_registration()
            elif new_mode == "detection":
                self.start_detection()
        except Exception as e:
            import traceback
            logger.error(f"Error in mode_change_callback: {e}")
            traceback.print_exc()

    def start_registration(self):
        logger.info("[Mode] Registration Mode Activated")
        self.registration_mgr.start()

    def start_detection(self):
        try:
            essentials, categories, active_cats, active_cals = self.schedule_mgr.get_expected_tags_for_now()
            self.essential_tags = essentials
            self.category_tags = categories
            
            # Combine names for UI
            all_active_names = (active_cats or []) + (active_cals or [])
            schedule_name_str = " + ".join(all_active_names) if all_active_names else "None"
            self.active_schedule_name = schedule_name_str
            
            # Prepare info for V2 UI
            days_range = ""
            time_str = ""
            
            # Prioritize calendar time info if calendar is active
            if active_cals:
                cal_data = self.schedule_mgr.schedule_data.get("calendar", {})
                info = cal_data.get(active_cals[0], {})
                days_range = str(info.get("calendarDate", ""))
                st = str(info.get('startTime', '') or "00:00")
                et = str(info.get('endTime', '') or "23:59")
                time_str = f"{st} – {et}"
            elif active_cats:
                cat_data = self.schedule_mgr.schedule_data.get("categories", {})
                info = cat_data.get(active_cats[0], {})
                
                # Convert list of integers to day names (Assuming 0=Sun, 1=Mon...)
                day_names = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
                days_list = info.get("days", [])
                
                if days_list:
                    # Sort days to maintain a consistent order
                    sorted_days = sorted(days_list)
                    days_str_list = [day_names[d] for d in sorted_days if 0 <= d <= 6]
                    days_range = ", ".join(days_str_list)
                else:
                    # Fallback to string if available, otherwise default
                    days_range = str(info.get("days_str", "Mon – Fri"))
                    
                st = str(info.get('startTime', '08:30'))
                et = str(info.get('endTime', '17:00'))
                time_str = f"{st} – {et}"
            
            # Hide time if there are multiple overlapping schedules
            if len(all_active_names) >= 2:
                days_range = datetime.datetime.now().strftime("%Y-%m-%d")
                time_str = ""
            
            if all_active_names:
                self.active_schedule_info = {
                    "name": str(schedule_name_str),
                    "days": str(days_range),
                    "time": str(time_str)
                }
            else:
                self.active_schedule_info = None

            # Monitor all expected tags combined
            all_expected = list(set(essentials) | set(categories))
            self.detection_mgr.set_expected_tags(all_expected)
            
            logger.info(f"[Mode] Detection Mode Activated | Schedule: {schedule_name_str}")
            logger.info(f"Essentials: {essentials} | Category Items: {categories}")
            self.detection_mgr.start()
        except Exception as e:
            import traceback
            logger.error(f"Error in start_detection: {e}")
            traceback.print_exc()

    def stop_all_modules(self):
        """Safely stop hardware-related threads. Firebase listeners stay active."""
        self.registration_mgr.stop()
        self.detection_mgr.stop()

    def run_ui(self):
        """Main UI Loop (Runs on Main Thread)"""
        print("[UI] Main loop running...")
        while self.is_running:
            dt = self.clock.tick(60) / 1000.0
            
            # Update Animation Ticks
            if self.current_mode == "registration":
                current_tag = self.registration_mgr.last_tag
                if current_tag:
                    if current_tag != self.last_detected_tag_in_reg:
                        # New tag detected! Start checkmark animation
                        self.reg_check_tick = 0.0
                        self.last_detected_tag_in_reg = current_tag
                    
                    self.reg_check_tick = min(self.reg_check_tick + dt * 1.5, 1.0)
                else:
                    self.reg_check_tick = 0.0
                    self.last_detected_tag_in_reg = None

            # Event Handling
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    self.is_running = False
                if event.type == pygame.KEYDOWN:
                    if event.key == pygame.K_r: 
                        self.mode_change_callback("registration")
                    elif event.key == pygame.K_d: 
                        self.mode_change_callback("detection")
                    elif event.key == pygame.K_i: 
                        self.mode_change_callback("idle")
                    elif event.key == pygame.K_UP:
                        if self.current_mode == "idle":
                            self.current_power = min(30.0, self.current_power + 2.0)
                            self.update_reader_power()
                    elif event.key == pygame.K_DOWN:
                        if self.current_mode == "idle":
                            self.current_power = max(12.0, self.current_power - 2.0)
                            self.update_reader_power()
                    elif event.key == pygame.K_s: 
                        if self.current_mode == "detection":
                            state = self.detection_mgr.scan_state
                            if state == "idle":
                                self.detection_mgr.start_manual_scan()
                            else:
                                # "scanning" or "done" -> reset to idle
                                self.detection_mgr.reset_scan()
                    elif event.key == pygame.K_ESCAPE:
                        self.is_running = False

            # --- Drawing ---
            self.screen.fill(C_BG)
            
            # Draw Header (Pass current power)
            self.ui_renderer.draw_header(self.screen, self.current_mode, self.current_power)
            
            # Draw Main Screens by Mode
            if self.current_mode == "registration":
                reg_state = self.registration_mgr.last_tag_status
                self.ui_renderer.draw_registration_screen(self.screen, reg_state, self.registration_mgr.last_tag, self.reg_check_tick)
                self.ui_renderer.draw_footer(self.screen, self.current_mode)
                
            elif self.current_mode == "detection":
                summary = self.detection_mgr.get_detection_summary()
                inventory = self.firebase_handler.inventory_map
                
                # Prepare data for V2 UI (No emojis)
                essential_items = []
                for epc in self.essential_tags:
                    name = inventory.get(epc, epc)
                    essential_items.append((epc, name))
                
                scheduled_items = []
                for epc in self.category_tags:
                    name = inventory.get(epc, epc)
                    scheduled_items.append((epc, name))
                
                # Get total counts for footer
                all_expected = set(self.essential_tags) | set(self.category_tags)
                detected_count = len(summary['confirmed'])
                total_count = len(all_expected)

                # Draw Footer with counts
                self.ui_renderer.draw_footer(self.screen, self.current_mode, detected_count, total_count)

                # Fetch active schedule info for subtitle
                # active_schedule_info should be updated in start_detection
                self.ui_renderer.draw_detection_screen(
                    self.screen, 
                    summary, 
                    essential_items,
                    scheduled_items,
                    inventory, 
                    self.active_schedule_info
                )
            else: # idle or other
                self.ui_renderer.draw_footer(self.screen, self.current_mode)
            
            pygame.display.flip()

    def start(self):
        # 1. Start Firebase Data Listener
        listener_thread = threading.Thread(target=self.firebase_mode_listener, daemon=True)
        listener_thread.start()
        
        # 2. Start Schedule Time Monitoring
        schedule_thread = threading.Thread(target=self.schedule_mgr.monitor_time_loop, daemon=True)
        schedule_thread.start()
        
        # 3. Start UI (Blocking)
        try:
            self.run_ui()
        finally:
            print("[System] Shutting down... cleaning up threads")
            self.is_running = False
            self.stop_all_modules()
            self.firebase_handler.stop()
            self.schedule_mgr.stop()
            pygame.quit()
            print("[System] Shutdown complete")
            sys.exit()

if __name__ == "__main__":
    app = MainApp()
    app.start()
