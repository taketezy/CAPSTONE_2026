#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Detection Manager (Dual Reader Supported)
Created: 2026-05-12
Role: Monitors all tags in range from multiple readers and compares with expected tags.
"""

import threading
import time
from modules.rfid_protocol import RFIDProtocol
from utils.logger import setup_logger

logger = setup_logger(__name__)

class DetectionManager:
    def __init__(self, serial_obj_tuple=None):
        self.is_running = False
        # serial_obj_tuple can be a single serial object or a tuple/list of them
        if isinstance(serial_obj_tuple, (tuple, list)):
            self.serials = [s for s in serial_obj_tuple if s is not None]
        else:
            self.serials = [serial_obj_tuple] if serial_obj_tuple else []
            
        self.threads = []
        self.detected_tags = set()
        self.expected_tags = set()
        self._tags_lock = threading.Lock()
        
        # Manual Scan States
        self.scan_state = "idle" # "idle", "scanning", "done"

    def start_manual_scan(self):
        with self._tags_lock:
            self.scan_state = "scanning"
        logger.info("[Detection] Manual scan started (Infinite).")

    def reset_scan(self):
        with self._tags_lock:
            self.scan_state = "idle"
            self.detected_tags.clear()
        logger.info("[Detection] Scan stopped and reset. All tags cleared.")

    def set_expected_tags(self, tags):
        with self._tags_lock:
            self.expected_tags = set(tags)
            logger.debug(f"Expected tags updated: {self.expected_tags}")

    def get_detected_tags(self):
        with self._tags_lock:
            return list(self.detected_tags)

    def get_missing_tags(self):
        with self._tags_lock:
            missing = self.expected_tags - self.detected_tags
            return list(missing)

    def get_detection_summary(self):
        with self._tags_lock:
            detected = self.detected_tags
            expected = self.expected_tags
            confirmed = expected & detected
            missing = expected - detected
            unexpected = detected - expected
            is_complete = len(expected) > 0 and len(missing) == 0
            
            return {
                'expected': list(expected),
                'detected': list(detected),
                'confirmed': list(confirmed),
                'missing': list(missing),
                'unexpected': list(unexpected),
                'is_complete': is_complete
            }

    def start(self):
        """Start independent detection threads for each reader"""
        if self.is_running:
            return
        self.is_running = True
        self.detected_tags.clear()
        self.scan_state = "scanning"
        
        self.threads = []
        for i, ser in enumerate(self.serials):
            t = threading.Thread(target=self._run_reader, args=(ser, f"Reader_{i+1}"), daemon=True)
            self.threads.append(t)
            t.start()
            
        logger.info(f"Detection started with {len(self.threads)} reader thread(s).")

    def stop(self):
        """Stop all detection threads"""
        self.is_running = False
        for t in self.threads:
            t.join(timeout=1.5)
        self.threads.clear()
        logger.info("All detection threads stopped.")

    def _run_reader(self, ser_obj, reader_name):
        """Independent Polling Loop for a Single Reader"""
        if not ser_obj or not ser_obj.is_open:
            logger.warning(f"[{reader_name}] Serial port is not available.")
            return

        try:
            # 1. Stop any previous operation and clear buffer
            ser_obj.write(RFIDProtocol.build_frame(RFIDProtocol.CMD_STOP_MULTI))
            time.sleep(0.1)
            ser_obj.reset_input_buffer()
        except Exception as e:
            logger.error(f"[{reader_name}] Initialization failed: {e}")

        while self.is_running:
            current_state = self.scan_state
            
            if current_state == "scanning":
                if ser_obj and ser_obj.is_open:
                    try:
                        cmd_frame = RFIDProtocol.build_frame(RFIDProtocol.CMD_MULTI_INVENTORY)
                        ser_obj.write(cmd_frame)
                        ser_obj.flush()
                        
                        time.sleep(0.1)
                        
                        if ser_obj.in_waiting > 0:
                            raw_response = ser_obj.read(ser_obj.in_waiting)
                            frames = RFIDProtocol.split_frames(raw_response)
                            
                            new_tags = set()
                            for f_type, f_cmd, f_payload in frames:
                                if f_cmd in ('U', 'Q'):
                                    epc = RFIDProtocol.parse_tag_data(f_payload)
                                    if epc:
                                        new_tags.add(epc)
                                        
                            if new_tags:
                                with self._tags_lock:
                                    # Latching: Unified union from any active reader
                                    self.detected_tags.update(new_tags)

                    except Exception as e:
                        logger.error(f"Error in {reader_name} loop: {e}")
                        time.sleep(0.5)
            else:
                time.sleep(0.1)

        # Cleanup when thread is exiting
        try:
            if ser_obj and ser_obj.is_open:
                ser_obj.write(RFIDProtocol.build_frame(RFIDProtocol.CMD_STOP_MULTI))
                logger.info(f"[{reader_name}] Sent CMD_STOP_MULTI upon stopping.")
        except Exception as e:
            logger.error(f"[{reader_name}] Failed to clean up properly: {e}")