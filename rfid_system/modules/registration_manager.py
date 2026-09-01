#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Registration Manager (Dual Reader Supported)
Created: 2026-05-10
Role: Reads single tag from multiple RFID readers and extracts EPC for registration.
"""

import threading
import time
from modules.rfid_protocol import RFIDProtocol
from utils.logger import setup_logger

logger = setup_logger(__name__)

# Serial Stabilization Constants
MAX_RETRY       = 3    
RETRY_DELAY     = 0.3  
SCAN_TIMEOUT    = 0.1  

class RegistrationManager:
    def __init__(self, serial_obj_tuple=None):
        self.is_running = False
        if isinstance(serial_obj_tuple, (tuple, list)):
            self.serials = [s for s in serial_obj_tuple if s is not None]
        else:
            self.serials = [serial_obj_tuple] if serial_obj_tuple else []
            
        self.threads = []
        self._reg_lock = threading.Lock() # Guard shared state variables
        
        self.last_tag = None
        self.last_tag_status = "idle" # idle, success, duplicate
        self._firebase_handler = None
        self.has_uploaded = False
        self.session_registered_tags = set()
        self.duplicate_hold_until = 0

    def set_firebase_handler(self, handler):
        self._firebase_handler = handler

    def start(self):
        """Start registration threads for all readers"""
        if self.is_running:
            return
        self.is_running = True
        self.last_tag = None  
        self.last_tag_status = "idle"
        self.has_uploaded = False
        self.duplicate_hold_until = 0
        self.session_registered_tags.clear()
        
        self.threads = []
        for i, ser in enumerate(self.serials):
            t = threading.Thread(target=self._run_reader, args=(ser, f"Reader_{i+1}"), daemon=True)
            self.threads.append(t)
            t.start()
        logger.info(f"Registration started with {len(self.threads)} reader thread(s).")

    def stop(self):
        """Stop all registration threads"""
        self.is_running = False
        for t in self.threads:
            t.join(timeout=1.5)
        self.threads.clear()
        logger.info("All registration threads stopped.")

    def _send_with_retry(self, ser_obj, cmd_frame, reader_name):
        """Send command with retry logic per unique reader"""
        for attempt in range(1, MAX_RETRY + 1):
            try:
                if not ser_obj or not ser_obj.is_open:
                    return None

                ser_obj.reset_input_buffer()
                ser_obj.write(cmd_frame)
                ser_obj.flush()
                time.sleep(SCAN_TIMEOUT)

                if ser_obj.in_waiting > 0:
                    raw = ser_obj.read(ser_obj.in_waiting)
                    frames = RFIDProtocol.split_frames(raw)
                    if frames:
                        return frames[0]

                time.sleep(RETRY_DELAY)
            except Exception as e:
                logger.error(f"[{reader_name}] Comm error (Attempt {attempt}/{MAX_RETRY}): {e}")
                time.sleep(RETRY_DELAY)
        return None

    def _run_reader(self, ser_obj, reader_name):
        """RFID Scan Loop for a designated reader"""
        IGNORE_TAGS = ["00B07A154C04802E90EDEE5E"]
        
        while self.is_running:
            cmd_frame = RFIDProtocol.build_frame(RFIDProtocol.CMD_SINGLE_INVENTORY)

            if ser_obj and ser_obj.is_open:
                result = self._send_with_retry(ser_obj, cmd_frame, reader_name)
                valid_tag_found = False

                if result:
                    f_type, f_cmd, f_payload = result
                    if f_cmd == 'Q':
                        epc = RFIDProtocol.parse_tag_data(f_payload)

                        if epc and epc not in IGNORE_TAGS:
                            valid_tag_found = True
                            
                            with self._reg_lock:
                                # 1. If already registered in this exact session, force success UI
                                if epc in self.session_registered_tags:
                                    self.last_tag = epc
                                    self.last_tag_status = "success"
                                else:
                                    # 2. New tag or duplicate check
                                    if self.last_tag != epc:
                                        logger.info(f"[{reader_name}] Tag Detected: {epc}")
                                    self.last_tag = epc

                                    is_duplicate = False
                                    if self._firebase_handler and epc in self._firebase_handler.inventory_map:
                                        if self.last_tag_status != "duplicate":
                                            logger.info(f"[{reader_name}] Duplicate tag: {epc}")
                                        self.last_tag_status = "duplicate"
                                        self.duplicate_hold_until = time.time() + 2.0
                                        is_duplicate = True
                                    else:
                                        self.last_tag_status = "success"

                                    if not is_duplicate and self._firebase_handler:
                                        if not self.has_uploaded:
                                            self._firebase_handler.upload_new_tag(epc)
                                            self.has_uploaded = True
                                            self.session_registered_tags.add(epc)
                                            logger.info(f"[{reader_name}] Firebase upload complete: {epc}")

                if valid_tag_found:
                    time.sleep(0.5)
                else:
                    with self._reg_lock:
                        # Tag removed or not found from this specific thread's scope
                        if self.last_tag_status == "duplicate":
                            if time.time() >= self.duplicate_hold_until:
                                self.last_tag = None
                                self.last_tag_status = "idle"
                        elif self.last_tag_status != "success":
                            self.last_tag = None
                            self.last_tag_status = "idle"
                    time.sleep(0.1)
            else:
                time.sleep(2)