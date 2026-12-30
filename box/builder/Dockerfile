# The app builder: Google's Android tools without Gradle, a cut-down Java 21 and builder.py.
FROM debian:13-slim AS tools
RUN apt-get update && apt-get install -y --no-install-recommends openjdk-21-jdk-headless unzip \
 && rm -rf /var/lib/apt/lists/*
# Build-tools 37.0.0 and the API 35 platform (revision 2), as listed in dl.google.com/android/repository/repository2-3.xml
ADD --checksum=sha256:01af179347cbcd9c208b7f8171f7b21f6dd1d2f85bcd15e88caa51d5d7b86060 \
    https://dl.google.com/android/repository/build-tools_r37_linux.zip /dl/build-tools.zip
ADD --checksum=sha256:0988cacad01b38a18a47bac14a0695f246bc76c1b06c0eeb8eb0dc825ab0c8e0 \
    https://dl.google.com/android/repository/platform-35_r02.zip /dl/platform.zip
# zipalign looks for libc++.so in lib64/ beside itself, and the apksigner script for its jar in lib/
RUN cd /dl && unzip -q build-tools.zip \
    android-37.0/aapt2 android-37.0/zipalign android-37.0/apksigner \
    android-37.0/lib/apksigner.jar android-37.0/lib/d8.jar android-37.0/lib64/libc++.so \
 && unzip -q platform.zip android-35/android.jar android-35/core-for-system-modules.jar \
 && mv android-37.0 /opt/android && mv android-35/android.jar /opt/android/
ENV PATH=/usr/lib/jvm/java-21-openjdk-amd64/bin:$PATH
# What javac compiles against, made the way the Android Gradle plugin makes it: Android's own java.* classes as
# a Java module image, so that Java 17 code is checked against what a phone has and not against this JDK.
RUN mkdir -p /w/classes /w/jmod && cd /w/classes && unzip -q /dl/android-35/core-for-system-modules.jar \
 && { echo 'module java.base {'; find . -name '*.class' -printf '%h\n' | sort -u | sed 's|^\./|exports |; s|/|.|g; s|$|;|'; echo '}'; } > ../module-info.java \
 && javac --system=none --patch-module java.base=. -d . ../module-info.java \
 && jmod create --module-version "$(jlink --version)" --target-platform linux-amd64 --class-path . ../jmod/java.base.jmod \
 && jlink --module-path ../jmod --add-modules java.base --disable-plugin system-modules --output /opt/android/system \
 && cp /usr/lib/jvm/java-21-openjdk-amd64/lib/jrt-fs.jar /opt/android/system/lib/
# Only the parts of Java that javac, keytool, d8 and apksigner use. Every JVM started from it gets a small heap
# and leaves nothing in /tmp; the class archive makes each of the five starts in a build quicker.
RUN cd /opt/android/lib \
 && jlink --add-modules "jdk.compiler,$(jdeps --ignore-missing-deps --multi-release 21 --print-module-deps d8.jar apksigner.jar)" \
    --strip-java-debug-attributes --no-header-files --no-man-pages --generate-cds-archive \
    --add-options="-Xmx256m -XX:+UseSerialGC -XX:TieredStopAtLevel=1 -XX:-UsePerfData" --output /opt/java \
 && rm /opt/java/lib/server/classes_nocoops.jsa

FROM debian:13-slim
RUN apt-get update && apt-get install -y --no-install-recommends python3 \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --uid 1000 --no-create-home builder \
 && install -d -o builder -m 700 /keys
COPY --from=tools /opt /opt
COPY builder.py /app/builder.py
ENV PATH=/opt/java/bin:/opt/android:$PATH LANG=C.UTF-8
USER builder
CMD ["python3", "-u", "/app/builder.py"]
