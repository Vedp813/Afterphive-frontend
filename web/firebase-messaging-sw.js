importScripts("https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js");
importScripts("https://www.gstatic.com/firebasejs/10.14.1/firebase-messaging-compat.js");

firebase.initializeApp({
  apiKey: "AIzaSyBe93H_z37r24DxC5D77RrzcQnekwooXHY",
  authDomain: "awalk-145dc.firebaseapp.com",
  projectId: "awalk-145dc",
  storageBucket: "awalk-145dc.firebasestorage.app",
  messagingSenderId: "585524272623",
  appId: "1:585524272623:web:c3ca768aa22bb1c8652a1a",
  measurementId: "G-4NSHK40YX0",
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const notificationTitle = payload?.notification?.title || "AfterPhive";
  const notificationOptions = {
    body: payload?.notification?.body || "New evening game update on AfterPhive!",
    icon: "/icons/Icon-192.png",
  };
  self.registration.showNotification(notificationTitle, notificationOptions);
});
