#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
중앙 로깅 설정 모듈
역할: 콘솔 + 파일 동시 로깅 — 라즈베리파이 배포 후 오류 추적용
사용법: from utils.logger import setup_logger; logger = setup_logger(__name__)
"""

import logging
import os
from datetime import datetime


def setup_logger(name: str, level: int = logging.DEBUG) -> logging.Logger:
    """
    모듈별 로거 생성 및 반환
    - 콘솔 핸들러: INFO 이상 출력
    - 파일 핸들러: DEBUG 이상 전부 기록 → logs/rfid_YYYYMMDD.log
    중복 호출 시 기존 로거 재사용 (핸들러 중복 방지)
    """
    logger = logging.getLogger(name)
    if logger.handlers:          # 이미 설정된 로거 재사용
        return logger

    logger.setLevel(level)
    fmt = logging.Formatter(
        "[%(asctime)s] [%(levelname)-8s] [%(name)-22s] %(message)s",
        datefmt="%Y-%m-%d %H:%M:%S"
    )

    # ── 콘솔 핸들러 (INFO 이상) ──────────────────────────────────────────
    ch = logging.StreamHandler()
    ch.setLevel(logging.INFO)
    ch.setFormatter(fmt)
    logger.addHandler(ch)

    # ── 파일 핸들러 (DEBUG 이상) ─────────────────────────────────────────
    # 저장 위치: source code/logs/rfid_YYYYMMDD.log
    log_dir = os.path.join(
        os.path.dirname(os.path.abspath(__file__)), '..', 'logs'
    )
    os.makedirs(log_dir, exist_ok=True)
    log_file = os.path.join(log_dir, f"rfid_{datetime.now().strftime('%Y%m%d')}.log")

    fh = logging.FileHandler(log_file, encoding='utf-8')
    fh.setLevel(logging.DEBUG)
    fh.setFormatter(fmt)
    logger.addHandler(fh)

    return logger
